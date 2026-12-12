"""Bounded, content-addressed observation cache, scoped to a ReAct episode.

A cache miss is preferable to a stale observation. A partial filesystem walk,
symlink, read error or budget overrun is never treated as a stable snapshot.
Single-file reads avoid scanning unrelated files; global searches are cached
only when the complete bounded workspace can be fingerprinted.
"""
from __future__ import annotations

import asyncio
import hashlib
import json
import os
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Awaitable, Callable

__all__ = ["ObservationCache", "CACHEABLE_TOOLS", "READ_ONLY_TOOLS"]
from gigaforge.cognitive_body import CACHEABLE_TOOLS, READ_ONLY_TOOLS


@dataclass
class ObservationCache:
    root: Path | str | None = None
    max_entries: int = 64
    max_files: int = 2000
    max_scan_bytes: int = 32 * 1024 * 1024
    max_observation_chars: int = 100_000
    _entries: dict[str, tuple[str, str]] = field(default_factory=dict, init=False)
    _pending: dict[str, str | None] = field(default_factory=dict, init=False)
    hits: int = 0
    misses: int = 0
    bypasses: int = 0

    def _workspace_stamp(self, tool: str = "", action_input: Any = "") -> str | None:
        if self.root is None:
            return ""  # explicit rootless compatibility mode
        try:
            root = Path(self.root).resolve()
            if not root.is_dir():
                return None
        except (OSError, RuntimeError):
            return None
        digest = hashlib.sha256()
        total = count = 0

        def add(path: Path) -> bool:
            nonlocal total, count
            if path.is_symlink() or not path.is_file():
                return False
            size = path.stat().st_size
            if count >= self.max_files or total + size > self.max_scan_bytes:
                return False
            # Bound actual reads too, even if a concurrent writer grows the file.
            with path.open("rb") as stream:
                body = stream.read(self.max_scan_bytes - total + 1)
            if len(body) != size or total + len(body) > self.max_scan_bytes:
                return False
            digest.update(os.fsencode(str(path.relative_to(root))))
            digest.update(b"\0" + hashlib.sha256(body).digest())
            count += 1
            total += len(body)
            return True

        def walk_error(exc: OSError) -> None:
            raise exc

        try:
            if tool in {"read_file", "read_structure"} and isinstance(action_input, str):
                rel = action_input.strip()
                if tool == "read_structure":
                    rel = rel.strip("\"'`")
                path = (root / rel).resolve()
                if root not in path.parents or not add(path):
                    return None
            else:
                for current, dirs, files in os.walk(root, onerror=walk_error):
                    dirs[:] = sorted(dirs)
                    # Do not silently ignore paths that a search might follow.
                    if any((Path(current) / d).is_symlink() for d in dirs):
                        return None
                    for name in sorted(files):
                        if not add(Path(current) / name):
                            return None
        except (OSError, ValueError, RuntimeError):
            return None
        return digest.hexdigest()

    @staticmethod
    def _key(tool: str, action_input: Any) -> str:
        try:
            payload = json.dumps(action_input, sort_keys=True, ensure_ascii=False)
        except (TypeError, ValueError):
            payload = str(action_input)
        return f"{tool}\x00{payload}"

    def _lookup(self, key: str, stamp: str | None) -> str | None:
        entry = self._entries.pop(key, None)
        if stamp is not None and entry is not None and entry[0] == stamp:
            self._entries[key] = entry
            self.hits += 1
            return entry[1]
        self.misses += 1
        if stamp is None:
            self.bypasses += 1
        return None

    def _store(self, key: str, before: str | None, after: str | None, observation: str) -> None:
        if (after is None or after != before or self.max_entries <= 0
                or not isinstance(observation, str)
                or observation.lstrip().startswith("ERROR:")
                or len(observation) > self.max_observation_chars):
            return
        self._entries.pop(key, None)
        while len(self._entries) >= self.max_entries:
            self._entries.pop(next(iter(self._entries)))
        self._entries[key] = (after, observation)

    async def observe(self, tool: str, action_input: Any,
                      execute: Callable[[], Awaitable[str]]) -> tuple[str, bool]:
        """Lookup and execute with a local before/after ticket (safe across awaits)."""
        if tool not in CACHEABLE_TOOLS:
            return await execute(), False
        key = self._key(tool, action_input)
        before = await asyncio.to_thread(self._workspace_stamp, tool, action_input)
        hit = self._lookup(key, before)
        if hit is not None:
            return hit, True
        raw = await execute()
        if before is not None:
            after = await asyncio.to_thread(self._workspace_stamp, tool, action_input)
            self._store(key, before, after, raw)
        return raw, False

    def get(self, tool: str, action_input: Any) -> str | None:
        """Compatibility API for synchronous callers; use observe in agents."""
        if tool not in CACHEABLE_TOOLS:
            return None
        key = self._key(tool, action_input)
        stamp = self._workspace_stamp(tool, action_input)
        value = self._lookup(key, stamp)
        if value is None:
            if len(self._pending) >= max(1, self.max_entries):
                self._pending.pop(next(iter(self._pending)))
            self._pending[key] = stamp
        return value

    def put(self, tool: str, action_input: Any, observation: str) -> None:
        if tool not in CACHEABLE_TOOLS:
            return
        key = self._key(tool, action_input)
        stamp = self._workspace_stamp(tool, action_input)
        self._store(key, self._pending.pop(key, stamp), stamp, observation)

    def clear(self) -> None:
        self._entries.clear()
        self._pending.clear()

    def describe(self) -> dict[str, Any]:
        return {"entries": len(self._entries), "hits": self.hits, "misses": self.misses,
                "bypasses": self.bypasses, "cacheable_tools": sorted(CACHEABLE_TOOLS)}
