\# LLM-Driven NPCs for Godot

&#x20;

NPCs in a Godot 4 game that decide what to do using a language model. Each NPC has stats (energy, social energy, hunger), a Big Five personality, relationships, and a daily schedule. Every game hour (and whenever an activity finishes) the NPC sends its state to a small FastAPI server, which asks an LLM on Groq for a decision. The NPC then walks (A\* pathfinding over your TileMapLayers) to the chosen location, plays the matching animation, and updates its stats.

&#x20;

```

Godot (NPC state) --HTTP POST /tick--> FastAPI (agent.py) --> Groq LLM

&#x20;       ^                                                        |

&#x20;       +------------- JSON decision (task, location) <----------+

```

&#x20;

\## Features

&#x20;

\- LLM decides \*\*where to go and what to do\*\* from stats, personality and schedule

\- Needs system: energy, social energy and hunger decay over time and refill on tasks (`eat`, `talk`, `sleep`)

\- Tile-based A\* pathfinding that respects walls and obstacles

\- Task name = animation name (`work`, `eat`, `talk`, `sleep`, plus hobbies)

\- On-screen debug overlay: live stats per NPC and a fading log of request, response and decision

&#x20;

\## Requirements

&#x20;

\- \*\*Godot 4.x\*\* (developed on 4.7)

\- \*\*Python 3.10+\*\*

\- A free \*\*Groq API key\*\* from https://console.groq.com

&#x20;

\## Project layout

&#x20;

> Adjust the names below to match your repo.

&#x20;

```

/server

&#x20; agent.py                # FastAPI server that calls Groq

/godot

&#x20; npc.gd                  # NPC data, stats and decay

&#x20; NPCAIBridge.gd          # sends requests, receives decisions

&#x20; NPCController.gd        # walking, arrival, animations, stat effects

&#x20; NPCDataExporter.gd      # builds the JSON payload

&#x20; NavGrid.gd              # A\* grid built from TileMapLayers

&#x20; time\_ui.gd              # clock + debug overlay

```

&#x20;

\## 1. Set up the server

&#x20;

```bash

cd server

python -m venv venv

\# Windows:  venv\\Scripts\\activate

\# Mac/Linux: source venv/bin/activate

&#x20;

pip install fastapi uvicorn httpx pydantic

```

&#x20;

\### Add your Groq key and model

&#x20;

For safety, the API key, model and URL are \*\*empty strings\*\* in `agent.py`. Fill them in before running:

&#x20;

```python

GROQ\_API\_KEY = ""   # your key, starts with gsk\_

GROQ\_MODEL = ""     # e.g. "openai/gpt-oss-20b"

GROQ\_URL = ""       # https://api.groq.com/openai/v1/chat/completions

```

&#x20;

To list the models your key can use:

&#x20;

```bash

curl https://api.groq.com/openai/v1/models -H "Authorization: Bearer YOUR\_KEY"

```

&#x20;

Pick a chat model that supports JSON mode (for example `openai/gpt-oss-20b` or `openai/gpt-oss-120b`). Groq retires models from time to time, so if you get a 404 `model\_not\_found`, re-check the list.

&#x20;

> \*\*Never commit your real key.\*\* Prefer an environment variable and read it with `os.environ\["GROQ\_API\_KEY"]`, or add the file with your key to `.gitignore`. If a key is ever pushed or pasted publicly, delete it in the Groq console and create a new one.

&#x20;

\### Run it

&#x20;

```bash

uvicorn agent:app --host 127.0.0.1 --port 8000

```

&#x20;

Test it without Godot at http://127.0.0.1:8000/docs (FastAPI's built-in Swagger UI) using `POST /tick`.

&#x20;

\## 2. Set up Godot

&#x20;

1\. Open the `godot` project in Godot 4.

2\. \*\*Autoload `GameTime`\*\* (Project Settings > Globals > Autoload). The scripts expect it to provide `hour`, `minute`, `day`, `get\_time\_string()` and a `minute\_changed(hour, minute)` signal. One game minute = one real second by default, so one game hour = one real minute.

3\. \*\*NPC scene structure\*\* (each NPC):

&#x20;

```

NPC (CharacterBody2D)          <- npc.gd

├── AnimatedSprite2D

├── CollisionShape2D

├── NPCDataExporter (Node)     <- NPCDataExporter.gd

├── NPCController (Node)       <- NPCController.gd

└── NPCAIBridge (Node)         <- NPCAIBridge.gd

&#x20;   └── HTTPRequest

```

&#x20;

&#x20;  Node names matter because the scripts look children up by name.

&#x20;

4\. \*\*Pathfinding:\*\* add a `Node2D` called `NavGrid` to your world scene with `NavGrid.gd`. Assign the \*\*Ground Layer\*\* (your walkable `TileMapLayer`) and add every wall/obstacle layer to \*\*Obstacle Layers\*\*. Press \*\*F4\*\* in-game to toggle the grid overlay (green = walkable, red = blocked).

5\. \*\*Markers:\*\* add `Marker2D` nodes for each location and register them in the NPC's `location` dictionary. The names must match what the AI can return, for example `workplace`, `table\_to\_eat`, `bed`.

6\. \*\*Animations:\*\* in the NPC's `SpriteFrames`, create an animation for every task the NPC can do: `work`, `eat`, `talk`, `sleep`, and each hobby. Also add `walk\_up/down/left/right` and `idle\_up/down/left/right`. Turn on \*\*loop\*\* for the ones that should repeat.

7\. In the `NPCAIBridge` Inspector, check \*\*Api Url\*\* is `http://127.0.0.1:8000/tick`. (`127.0.0.1` is more reliable than `localhost` on Windows.)

&#x20;

\## 3. Configure an NPC

&#x20;

In the Inspector (or in `npc.gd`):

&#x20;

| Property | What it does |

| --- | --- |

| `npc\_name`, `speed` | Name and walking speed |

| `personality` | Big Five values from 0.0 to 1.0 |

| `relationships` | Dictionary of name to value (float) |

| `schedule` | Dictionary of hour to activity, e.g. `7.0: "Breakfast"` |

| `hobbies` | Extra tasks the NPC may choose |

| `energy`, `social\_energy`, `hunger` | Starting stats (0 to 100) |

| `\*\_decay\_per\_minute` | Stat loss per game minute |

&#x20;

\## How a decision works

&#x20;

1\. At the start, and at the top of each game hour, the NPC sends its state and schedule to `/tick`. It skips the request while walking.

2\. The server resolves the current scheduled activity and asks the LLM for JSON: `Interrupt`, `destinationLocation`, `todoTask`, plus reasoning.

3\. If `Interrupt = 1`, the NPC finds a path and walks to the marker.

4\. On arrival it sets its state, applies the task effect (`eat` sets hunger to 100, `talk` sets social energy to 100, `sleep` sets energy to 100) and plays the animation named after the task.

5\. Short activities (eating, talking, hobbies) finish after a while, return to `IDLE`, and ask for a new decision.

&#x20;

\## Debug overlay

&#x20;

\- Top-left: game clock and a live stats row per NPC (`E` energy, `S` social, `H` hunger, current state). Red means below the urgency threshold.

\- Below it: stacking log messages (sent, received, reasoning, decision, arrival) that fade after a few seconds.

\- \*\*F3\*\* hides or shows the overlay. Everything is also printed to Godot's Output panel.

&#x20;

\## Troubleshooting

&#x20;

| Problem | Likely cause |

| --- | --- |

| `404` from the server | Model name wrong or retired. Re-check with the models `curl` above |

| `401 Invalid API Key` | Key is empty or wrong in `agent.py` |

| `422` response | Payload shape or a state name not in the server's `Literal` |

| Request times out (`result 13`) | Use `127.0.0.1` instead of `localhost`, and make sure uvicorn is running |

| `NO PATH to ...` | Marker is sealed off by obstacle tiles or lies outside the ground layer. Use the F4 overlay |

| NPC stuck in an activity | The system prompt must define rules for every state (`IDLE`, `EATING`, `TALKING`, `HOBBY`, ...) |

| `Class "X" hides a global script class` | Two scripts share a `class\_name`. Delete the duplicate file |

| Task animation doesn't play | Animation name doesn't match the task, or it isn't set to loop |

&#x20;

\## Notes

&#x20;

\- The LLM can only choose tasks from `available\_tasks` and locations from `important\_locations`, both generated from the NPC's data.

\- Each request costs a Groq call, so mind the rate limits if you have many NPCs. Requests are staggered by a small random delay.

\- Free-tier models and limits change, so check the Groq docs if something stops working.

&#x20;

\## License

&#x20;

Add your license here.

&#x20;

