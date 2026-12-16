# Docs

Start with [status.md](status.md) (what is built) and [backlog.md](backlog.md)
(what isn't, with ids). [stations.md](stations.md) is the generated station
registry, [manufacturers.md](manufacturers.md) the generated list of ship makers. Each folder holds the docs for one system; the system map in
`CLAUDE.md` at the repo root maps each system to its source files.

| Folder | What's in it |
|---|---|
| [economy/](economy/) | Stock, prices, the economy model, fuel and freight capacity balance |
| [industry/](industry/) | Recipes, manufacturing, mining, ammunition and electronics chains |
| [npc/](npc/) | A-Life design, NPC jobs and actions, captains (origins, history, hailing), passengers, used ships |
| [world/](world/) | Setting and lore, factions, the cartel, drug crises, wildcat sites, notables, world state, open space, the system-space nav mesh and cyclers, the plan for one continuous space per planet, and station roles and outposts |
| [player/](player/) | Player-facing systems: contracts |
| [tools/](tools/) | In-game tools such as the icon builder, and the MCP debug bridge |

A new doc goes in the folder of its system. If none fits, add a folder and a row here.
