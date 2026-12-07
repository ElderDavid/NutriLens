import asyncio

import httpx

from app.main import app, get_provider
from app.provider import MockFoodVisionProvider, UnconfiguredProvider

def post_image(content: bytes, content_type: str) -> httpx.Response:
    async def send() -> httpx.Response:
        transport = httpx.ASGITransport(app=app)
        async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
            return await client.post(
                "/v1/food-estimates",
                files={"image": ("upload", content, content_type)},
            )

    return asyncio.run(send())


def test_default_provider_never_fabricates_an_estimate() -> None:
    app.dependency_overrides[get_provider] = lambda: UnconfiguredProvider()
    response = post_image(b"image", "image/jpeg")
    assert response.status_code == 503
    assert response.json()["detail"] == "Photo estimates are not configured"
    app.dependency_overrides.clear()


def test_mock_adapter_is_explicitly_marked_as_synthetic() -> None:
    app.dependency_overrides[get_provider] = lambda: MockFoodVisionProvider()
    response = post_image(b"image", "image/jpeg")
    assert response.status_code == 200
    assert response.json()["provider"] == "mock"
    assert response.json()["estimate_kind"] == "mock"
    app.dependency_overrides.clear()


def test_rejects_unsupported_upload_types() -> None:
    response = post_image(b"<svg/>", "image/svg+xml")
    assert response.status_code == 415


def test_rejects_oversized_uploads() -> None:
    response = post_image(b"x" * (8 * 1024 * 1024 + 1), "image/jpeg")
    assert response.status_code == 413
