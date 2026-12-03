import os
from pathlib import Path

from dotenv import load_dotenv


# NPC_Server/.env
PROJECT_ROOT = Path(__file__).resolve().parents[2]

load_dotenv(PROJECT_ROOT / ".env")


GEMINI_API_KEY = os.getenv("GEMINI_API_KEY")

MODEL_NAME = os.getenv(
    "MODEL_NAME",
    "gemini-3.5-flash-lite"
)
TEMPERATURE = float(
    os.getenv("TEMPERATURE", "0.7")
)

DAY_DURATION = int(
    os.getenv("DAY_DURATION", "300")
)

SIMULATION_STEP = int(
    os.getenv("SIMULATION_STEP", "5")
)


if not GEMINI_API_KEY:
    raise ValueError(
        "GEMINI_API_KEY not found in NPC_Server/.env"
    )