import json
import traceback
from typing import Literal
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
import httpx


import os

GROQ_API_KEY = ""  # or paste your key as a string for quick testing
GROQ_URL = ""
GROQ_MODEL = ""

app = FastAPI()

class CurrentState(BaseModel):
    current_time: float
    energy: float
    social_energy: float
    hunger: float
    state: Literal["IDLE", "WALKING", "WORKING", "SLEEPING", "EATING", "TALKING", "HOBBY"]
    relationship: dict[str, float]
    personality: dict[str, float]
    important_locations: list[str]
    available_tasks: list[str]

class SimulationTick(BaseModel):
    current_state: CurrentState
    schedule: dict[str, str]

class Personality(BaseModel):
    Openness: float = Field(ge=0.0, le=1.0)
    Conscientiousness: float = Field(ge=0.0, le=1.0)
    Extraversion: float = Field(ge=0.0, le=1.0)
    Agreeableness: float = Field(ge=0.0, le=1.0)
    Neuroticism: float = Field(ge=0.0, le=1.0)

class ActionOutput(BaseModel):
    Interrupt: Literal[0, 1]
    destinationLocation: str
    todoTask: str

class AgentResponse(BaseModel):
    reasoning: str = Field(min_length=15)
    relationship: dict[str, float]
    personality: Personality
    output: ActionOutput

SYSTEM_PROMPT = """
You are an NPC behavior controller. Evaluate the character's current_state and evaluated_facts to output a JSON decision.

Stat Scales (0 to 100):
- energy: 100 = fully rested, 0 = exhausted (below 40 = low energy, needs "sleep" at "bed").
- social_energy: 100 = socially full, 0 = lonely (below 40 = low social energy, desires "talk" or a hobby from available_tasks if Extraversion is high).
- hunger: 100 = full, 0 = starving (below 30 = high hunger, needs "eat" at "table_to_eat").

Schedule mapping (scheduled_activity_right_now -> task / location):
- "Breakfast", "Lunch", "Dinner" -> task "eat", location "table_to_eat".
- "Working" -> task "work", location "workplace".
- "Sleeping" -> task "sleep", location "bed".

Decision Rules:
1. State Check:
   - If state is "WALKING": Set Interrupt = 0, destinationLocation = "none", todoTask = "none".
   - If state is "IDLE", "EATING", "TALKING" or "HOBBY": the character is free to move on. Set Interrupt = 1 and pick the highest-priority task: urgent physiological need first, otherwise the task for scheduled_activity_right_now. Do not repeat the task matching the current state unless it is the scheduled activity or an urgent need.
   - If state is "WORKING" or "SLEEPING": Only set Interrupt = 1 if an urgent need (energy < 40, hunger < 30, or low social_energy with high Extraversion) OR the scheduled activity is a different activity than the current one. Otherwise set Interrupt = 0.
2. Personality Weighting:
   - When multiple needs compete (e.g., hunger vs. social_energy vs. schedule), weigh the character's Big Five personality (0.0 to 1.0): high Conscientiousness prioritizes schedule/work; high Extraversion prioritizes social tasks; urgent hunger (< 30) or low energy (< 40) overrides work.
3. Output Grounding:
   - When Interrupt = 1: "todoTask" MUST be an exact string from "available_tasks", and "destinationLocation" MUST be an exact string from "important_locations".
   - When Interrupt = 0: set "destinationLocation" = "none" and "todoTask" = "none".
   - Copy the exact keys and values of "relationship" and "personality" from current_state unchanged unless an extreme event occurred.
"""
def resolve_schedule(current_time: float, schedule: dict[str, str]) -> str:
    sorted_slots = sorted((float(k), v) for k, v in schedule.items())
    active = sorted_slots[-1][1]
    for start_hour, activity in sorted_slots:
        if current_time >= start_hour:
            active = activity
        else:
            break
    return active

@app.post("/tick", response_model=AgentResponse)
async def simulate_tick(payload: SimulationTick):
    try:
        active_activity = resolve_schedule(payload.current_state.current_time, payload.schedule)

        enriched_input = {
            "evaluated_facts": {
                "scheduled_activity_right_now": active_activity,
                "current_state_enum": payload.current_state.state,
                "energy_value": payload.current_state.energy,
                "social_energy_value": payload.current_state.social_energy,
                "hunger_value": payload.current_state.hunger
            },
            "current_state": payload.current_state.model_dump()
        }

        schema_hint = json.dumps(AgentResponse.model_json_schema())

        async with httpx.AsyncClient(timeout=60.0) as client:
            response = await client.post(
                GROQ_URL,
                headers={
                    "Authorization": f"Bearer {GROQ_API_KEY}",
                    "Content-Type": "application/json",
                },
                json={
                    "model": GROQ_MODEL,
                    "temperature": 0.0,
                    "response_format": {"type": "json_object"},
                    "messages": [
                        {
                            "role": "system",
                            "content": SYSTEM_PROMPT
                            + "\n\nRespond ONLY with a JSON object matching this JSON schema:\n"
                            + schema_hint,
                        },
                        {"role": "user", "content": json.dumps(enriched_input)},
                    ],
                },
            )
            response.raise_for_status()
            raw_content = response.json()["choices"][0]["message"]["content"]
            return json.loads(raw_content)

    except Exception as e:
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=f"{type(e).__name__}: {str(e)}")