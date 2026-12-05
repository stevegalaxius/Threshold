# Electronics and guided ammunition

Silicon, industrial acids and industrial gases go into electronics. They use ordinary finite stock, quoted freight, local prices and reservation-aware production.

| Producer | Facility | Rated hourly output |
|---|---|---:|
| Thule Prime (Luna, Earth) | Silicon refinery (surface) | 88 silicon |
| Haephestus Logistics (Mercury) | Silicon refinery (surface) | 53 silicon |
| Jita Orbital Logistics (Earth) | Silicon refinery (surface) | 35 silicon |
| Pele Works (Io, Jupiter) | Acid works (surface) | 44 industrial acids |
| Venus Logistics (Venus) | Acid works (surface) | 44 industrial acids |
| UAE-4 (Uranus), Olympus (Jupiter), UAE-7 (Uranus) | Gas skimmers | 60, 36, 24 industrial gases |
| Jita Orbital Logistics (Earth) | Electronics fabs (surface) | 30 batches / 240 electronics |
| Thule Prime (Luna, Earth) | Electronics factory | 18 batches / 144 electronics |
| Lumen Fabrication (Providence) | Electronics factory | 12 batches / 96 electronics |

Silicon and acids are abstract station extraction/refining, without additional mineable ores or intermediates. Each electronics batch consumes two silicon, one industrial acid and half a unit of industrial gases to make eight electronics. Guided ammunition is made at Gilgal Arsenal (Titan, Saturn); the table below gives its inputs. Electronics plants allocate by profit/customer demand; their maximum rate is not unconditional output. Raw suppliers have fixed capacity. Existing food shortage penalties apply to these facilities.

Every missile/torpedo batch consumes steel plates, explosives and electronics:

| Ammunition | Batch output | Steel | Explosives | Electronics | Processing time |
|---|---:|---:|---:|---:|---:|
| Missile S | 40 | 1 | 1 | 1 | 1 |
| Missile M | 20 | 2 | 2 | 1 | 1 |
| Missile L | 12 | 4 | 4 | 2 | 2 |
| Torpedo S | 4 | 4 | 8 | 2 | 2 |
| Torpedo M | 2 | 6 | 12 | 3 | 3 |
| Torpedo L | 1 | 8 | 16 | 4 | 4 |

All six types use the same service reserve policy as the other manufactured ammunition: two stacks at supported customer stations, none as a minimum at the producer, plus observed usage demand. NPC rearming consumes actual inventory and can be partial; shop timers cannot replenish these types. Freight and player purchases use the existing stock/usage paths. Drones and flares retain their previous supply behavior. Weapon behavior is unchanged.

There is no automatic electronics or raw-material opening stock. Facilities must receive their inputs through existing freight. Rates and batch sizes are initial gameplay tuning values; no new population or arbiter rules are introduced.

Run `love . --test` for the fast check suite.
