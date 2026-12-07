import os

from fastapi import Depends, FastAPI, File, HTTPException, UploadFile
from pydantic import BaseModel, Field

from .provider import FoodVisionProvider, ProviderNotConfigured, UnconfiguredProvider

MAX_IMAGE_BYTES = 8 * 1024 * 1024
ALLOWED_CONTENT_TYPES = {"image/jpeg", "image/png", "image/webp"}

app = FastAPI(title="NutriLens API", docs_url=None, redoc_url=None)
_provider: FoodVisionProvider = UnconfiguredProvider()


def get_provider() -> FoodVisionProvider:
    return _provider


class EstimateItemResponse(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    grams_low: int = Field(ge=1, le=3000)
    grams_high: int = Field(ge=1, le=3000)
    kcal_low: int = Field(ge=0, le=10000)
    kcal_high: int = Field(ge=0, le=10000)


class EstimateResponse(BaseModel):
    estimate_kind: str
    provider: str
    items: list[EstimateItemResponse]


@app.post("/v1/food-estimates", response_model=EstimateResponse)
async def estimate_food(
    image: UploadFile = File(...),
    provider: FoodVisionProvider = Depends(get_provider),
) -> EstimateResponse:
    if image.content_type not in ALLOWED_CONTENT_TYPES:
        raise HTTPException(status_code=415, detail="Unsupported image type")

    image_bytes = await image.read(MAX_IMAGE_BYTES + 1)
    await image.close()
    if not image_bytes:
        raise HTTPException(status_code=400, detail="Empty image")
    if len(image_bytes) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Image is too large")

    try:
        result = await provider.estimate(image_bytes)
    except ProviderNotConfigured as exc:
        raise HTTPException(status_code=503, detail="Photo estimates are not configured") from exc

    return EstimateResponse(
        estimate_kind=result.estimate_kind,
        provider=result.provider,
        items=[EstimateItemResponse(**item.__dict__) for item in result.items],
    )


def configure_provider_from_environment() -> None:
    """Placeholder for a future provider adapter; secrets are server-side only."""
    # Read the selection, never credentials, into app code here. Until an adapter
    # is added, the safe unavailable provider remains active.
    os.getenv("NUTRILENS_PROVIDER", "unconfigured")
