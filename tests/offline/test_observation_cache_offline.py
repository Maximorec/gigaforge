"""Dependency-free tests of the real cache module (no mocked runtime)."""
import asyncio
import importlib.util
import sys
from pathlib import Path

import pytest


# The package __init__ imports optional-in-this-environment parser dependencies.
# Load the actual standalone module for offline execution, not a fake package.
_path = Path(__file__).resolve().parents[2] / 'gigaforge/agents/observation_cache.py'
_spec = importlib.util.spec_from_file_location('gf_offline_cache', _path)
_module = importlib.util.module_from_spec(_spec)
sys.modules[_spec.name] = _module
_spec.loader.exec_module(_module)
Cache = _module.ObservationCache


def test_scope_ignores_unrelated_mutations(tmp_path):
    p = tmp_path / 'a.py'; p.write_text('old')
    cache = Cache(root=tmp_path, max_files=1)
    cache.put('read_file', 'a.py', 'old')
    (tmp_path / 'unrelated').write_text('new')
    assert cache.get('read_file', 'a.py') == 'old'
    p.write_text('new')
    assert cache.get('read_file', 'a.py') is None


def test_capped_tree_fails_closed(tmp_path):
    (tmp_path / 'a').write_text('a')
    (tmp_path / 'z').write_text('z')
    cache = Cache(root=tmp_path, max_files=1)
    cache.put('grep', 'z', 'z')
    assert cache.get('grep', 'z') is None
    assert cache.bypasses == 1


def test_byte_budget_fails_closed(tmp_path):
    (tmp_path / 'a').write_text('1234')
    cache = Cache(root=tmp_path, max_scan_bytes=3)
    cache.put('read_file', 'a', '1234')
    assert cache.get('read_file', 'a') is None


def test_error_never_cached(tmp_path):
    cache = Cache(root=tmp_path)
    cache.put('grep', 'x', 'ERROR: transient')
    assert cache.get('grep', 'x') is None


def test_lru_and_zero_capacity(tmp_path):
    cache = Cache(root=tmp_path, max_entries=2)
    cache.put('grep', 'a', 'a'); cache.put('grep', 'b', 'b')
    assert cache.get('grep', 'a') == 'a'
    cache.put('grep', 'c', 'c')
    assert cache.get('grep', 'b') is None
    assert cache.get('grep', 'a') == 'a'
    disabled = Cache(root=tmp_path, max_entries=0)
    disabled.put('grep', 'x', 'x')
    assert disabled.get('grep', 'x') is None


def test_concurrent_change_not_cached(tmp_path):
    path = tmp_path / 'a'; path.write_text('old')
    cache = Cache(root=tmp_path)
    async def execute():
        path.write_text('new')
        return 'old'
    assert asyncio.run(cache.observe('read_file', 'a', execute)) == ('old', False)
    assert cache.get('read_file', 'a') is None


def test_async_hit_and_write_bypass(tmp_path):
    (tmp_path / 'a').write_text('a')
    cache = Cache(root=tmp_path)
    calls = []
    async def execute():
        calls.append(1)
        return 'a'
    async def run():
        assert await cache.observe('read_file', 'a', execute) == ('a', False)
        assert await cache.observe('read_file', 'a', execute) == ('a', True)
        for _ in range(2):
            assert await cache.observe('write_file', 'a', execute) == ('a', False)
    asyncio.run(run())
    assert len(calls) == 3


def test_missing_root_fails_closed(tmp_path):
    cache = Cache(root=tmp_path / 'missing')
    cache.put('grep', 'x', 'x')
    assert cache.get('grep', 'x') is None


def test_symlink_cannot_stamp_external_bytes(tmp_path):
    root = tmp_path / 'root'; root.mkdir()
    outside = tmp_path / 'secret'; outside.write_text('private')
    try:
        (root / 'link').symlink_to(outside)
    except (OSError, NotImplementedError):
        pytest.skip('no symlink support')
    cache = Cache(root=root)
    assert cache._workspace_stamp('read_file', 'link') is None
    assert cache._workspace_stamp('grep', 'x') is None
