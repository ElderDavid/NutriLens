from dataclasses import dataclass
from typing import Protocol


@dataclass(frozen=True)
class EstimateItem:
    name: str
    grams_low: int
    grams_high: int
    kcal_low: int
    kcal_high: int


@dataclass(frozen=True)
class EstimateResult:
    provider: str
    estimate_kind: str
    items: list[EstimateItem]


class FoodVisionProvider(Protocol):
    async def estimate(self, image_bytes: bytes) -> EstimateResult: ...


class ProviderNotConfigured(RuntimeError):
    pass


class UnconfiguredProvider:
    """Safe default: the API stays unavailable until a real provider is wired."""

    async def estimate(self, image_bytes: bytes) -> EstimateResult:
        raise ProviderNotConfigured("No multimodal provider is configured")


class MockFoodVisionProvider:
    """Synthetic test fixture only. Never use as a user-facing estimator."""

    async def estimate(self, image_bytes: bytes) -> EstimateResult:
        return EstimateResult(provider="mock", estimate_kind="mock", items=[])
