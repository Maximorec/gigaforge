"""Offline CLI and adapter contracts. Only the HTTP boundaries are synthetic."""

from __future__ import annotations

import json
from uuid import UUID

import httpx
import pytest
from typer.testing import CliRunner

from gigaforge import runtime_dependencies
from gigaforge.cli import app
from gigaforge.client import transport
from gigaforge.client.errors import UpstreamError
from gigaforge.config import get_settings
from gigaforge.core.sync_adapter import SyncChatClient
from gigaforge.providers import registry
from gigaforge.providers.base import ProviderError
from gigaforge.providers.openai_compat import OpenAICompatProvider

MODEL = {"id": "test-model", "owned_by": "fixture"}
USAGE = {"prompt_tokens": 7, "completion_tokens": 1, "total_tokens": 8}


def completion(content):
    return {"choices": [{"message": {"content": content}, "finish_reason": "stop"}], "usage": USAGE}


@pytest.fixture
def mock_http(monkeypatch):
    """Keep normal client ownership/cleanup but replace every async network transport."""
    clients = []
    init = httpx.AsyncClient.__init__

    def install(handler):
        def offline_init(client, *args, **kwargs):
            kwargs.update(transport=httpx.MockTransport(handler), trust_env=False)
            init(client, *args, **kwargs)
            clients.append(client)

        monkeypatch.setattr(httpx.AsyncClient, "__init__", offline_init)

    yield install
    assert clients and all(client.is_closed for client in clients)


@pytest.fixture
def giga_cli(monkeypatch, tmp_path, mock_http):
    """Exercise the actual Typer → runtime → sync adapter → client path."""
    monkeypatch.chdir(tmp_path)
    for name, value in {
        "GIGAFORGE_RUNTIME_PROFILE": "native",
        "GIGAFORGE_PROVIDER": "giga",
        "GIGAFORGE_AUTH_KEY": "Basic synthetic-credential",
        "GIGAFORGE_AUTH_URL": "https://auth.invalid/oauth",
        "GIGAFORGE_BASE_URL": "https://api.invalid/v1",
        "GIGAFORGE_SCOPE": "fixture",
        "GIGAFORGE_TLS_VERIFY_OFF": "0",
        "GIGAFORGE_CA_CERT": "",
        "GIGAFORGE_SKIP_MODEL_PROBE": "1",
        "GF_CORE__CHEAP_MODEL": MODEL["id"],
    }.items():
        monkeypatch.setenv(name, value)

    monkeypatch.setattr(registry, "_singleton", None)
    monkeypatch.setattr(registry, "_giga_client_holder", [])
    monkeypatch.setattr(runtime_dependencies, "_install", lambda *a, **k: pytest.fail("installer"))
    get_settings.cache_clear()

    statuses = []
    events = []
    ids = set()
    chats = []

    def next_status(stage):
        events.append(stage)
        if not statuses:
            pytest.fail(f"unexpected provider request: {stage}")
        return statuses.pop(0)

    class OAuth:
        def request(self, method, url, *, headers, data, **kwargs):
            uid = UUID(headers["RqUID"])
            assert uid not in ids
            ids.add(uid)
            assert (method, url) == ("POST", "https://auth.invalid/oauth")
            assert headers["Authorization"] == "Basic synthetic-credential"
            assert headers["Content-Type"] == "application/x-www-form-urlencoded"
            assert data == {"scope": "fixture"}
            status = next_status("oauth")
            token = {"access_token": f"synthetic-token-{len(ids)}", "expires_in": 1200}
            body = token if status == 200 else {"error": "scope denied"}
            return transport.Response(status=status, _body=json.dumps(body).encode())

    def respond(request):
        assert request.headers["Authorization"] == f"Bearer synthetic-token-{len(ids)}"
        if request.method == "GET":
            assert str(request.url) == "https://api.invalid/v1/models"
            status = next_status("models")
            body = {"data": [MODEL]}
        else:
            assert request.method == "POST"
            assert str(request.url) == "https://api.invalid/v1/chat/completions"
            status = next_status("chat")
            chats.append(json.loads(request.content))
            body = completion("pong")
        return httpx.Response(status, json=body if status == 200 else {"error": "rejected"})

    monkeypatch.setattr(transport, "RequestsTransport", lambda config: OAuth())
    mock_http(respond)

    def invoke(command, responses, expected_events, code=0):
        statuses.extend(responses)
        result = CliRunner().invoke(app, [command])
        assert result.exit_code == code, result.output
        assert events == expected_events.split(), result.output
        assert not statuses
        assert "synthetic-" not in result.output
        return result.output, chats

    yield invoke
    get_settings.cache_clear()


def test_models_never_sends_chat(giga_cli):
    output, _ = giga_cli("models", [200, 200], "oauth models")
    assert "test-model\tfixture" in output


@pytest.mark.parametrize("refresh", [False, True])
def test_smoke_sends_one_bounded_chat_and_only_replays_after_refresh(giga_cli, refresh):
    statuses = [200, 200] + ([401, 200] if refresh else []) + [200]
    expected = "oauth models chat" + (" oauth chat" if refresh else "")
    output, chats = giga_cli("smoke", statuses, expected)
    assert "chat ok: 'pong'" in output
    assert "'total_tokens': 8" in output
    assert chats == [
        {
            "model": MODEL["id"],
            "messages": [{"role": "user", "content": "Say 'pong' and nothing else."}],
            "stream": False,
            "temperature": 0.0,
            "max_tokens": 10,
        }
    ] * (2 if refresh else 1)


@pytest.mark.parametrize(
    ("responses", "events", "exit_code"),
    [
        ([403], "oauth", 3),
        ([200, 404], "oauth models", 1),
        ([200, 200, 422], "oauth models chat", 1),
        ([200, 200, 401, 200, 401], "oauth models chat oauth chat", 3),
    ],
)
def test_smoke_stops_at_failed_stage(giga_cli, responses, events, exit_code):
    output, _ = giga_cli("smoke", responses, events, exit_code)
    assert "chat ok" not in output
    assert ("auth error" if exit_code == 3 else "upstream error") in output


def compat_client():
    return SyncChatClient(
        OpenAICompatProvider(
            base_url="https://compat.invalid/v1/", api_key="fixture-bearer", model=MODEL["id"]
        )
    )


def test_compatible_provider_sends_bearer_and_preserves_structured_content(mock_http):
    messages = [{"role": "user", "content": "Счёт № 00001, ред 03301: 40,00 EUR"}]
    fmt = {"type": "json_object"}
    calls = []

    def respond(request):
        calls.append((request.method, str(request.url)))
        assert request.headers["Authorization"] == "Bearer fixture-bearer"
        if request.method == "GET":
            return httpx.Response(200, json={"data": [MODEL]})
        assert json.loads(request.content) == {
            "model": MODEL["id"],
            "messages": messages,
            "response_format": fmt,
            "temperature": 0.0,
            "max_tokens": 32,
        }
        parts = [{"text": '{"номера":["00001","03301"],'}, {"text": '"сума":"40,00 EUR"}'}]
        return httpx.Response(200, json=completion(parts))

    mock_http(respond)
    with compat_client() as client:
        assert client.list_models() == [MODEL]
        result = client.complete(messages, temperature=0.0, max_tokens=32, response_format=fmt)
        assert json.loads(result.content) == {"номера": ["00001", "03301"], "сума": "40,00 EUR"}
        assert (client.calls, client.usage_in, client.usage_out) == (1, 7, 1)
    assert calls == [
        ("GET", "https://compat.invalid/v1/models"),
        ("POST", "https://compat.invalid/v1/chat/completions"),
    ]


@pytest.mark.parametrize(("status", "error"), [(200, ProviderError), (429, UpstreamError)])
def test_compatible_provider_rejects_bad_responses_without_counting_usage(mock_http, status, error):
    mock_http(lambda request: httpx.Response(status, content=b"not JSON"))
    with compat_client() as client:
        with pytest.raises(error):
            client.complete([{"role": "user", "content": "ping"}])
        assert (client.calls, client.usage_in, client.usage_out) == (1, 0, 0)
