import json

ID = "1"

LAYOUT = \
"""
 #########
E#########
 #########
     #####
     #####
""".lstrip("\n")

ORIGIN = (1, 1)
TILES = {
    "#": 0,
    "E": 4,
}
PLAYER_SPAWN = (0, 0)



data = {
    "id": ID,
    "player_spawn": {
        "x": PLAYER_SPAWN[0],
        "y": PLAYER_SPAWN[1],
    },
    "tiles": [
        
    ]
}

for y, row in enumerate(LAYOUT.split("\n")):
    for x, char in enumerate(row):
        tile_type = TILES.get(char)
        if tile_type is None:
            continue
    
        data["tiles"].append({
            "coord": {
                "x": x - ORIGIN[0],
                "y": y - ORIGIN[1],
            },
            "type": TILES[char]
        })

print(data)

with open(f"../assets/levels/{ID}.json", "w") as f:
    json.dump(data, f, indent=4)
