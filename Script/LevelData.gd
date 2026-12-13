# LevelData.gd
# Podesavanja jednog nivoa. Svaki nivo je jedan .tres fajl u res://Levels/.
class_name LevelData
extends Resource

@export var level_title: String = "Nivo 1"
@export_multiline var intro_text: String = ""

@export_group("Red (queue)")
@export var queue_length: int = 6           # koliko ljudi stoji u redu
@export var shopper_hp: int = 20
@export var shopper_speed: float = 70.0
@export var aggro_range: float = 240.0      # na kojoj razdaljini se kupci naljute sami od sebe
@export_range(0.0, 1.0) var chaser_ratio: float = 0.0  # deo kupaca koji odmah izadje iz reda i juri te
@export var melee_damage: int = 8           # koliko boli kad te udare izbliza
@export var patience: float = 6.0           # posle koliko sekundi ljut kupac napusti red i krene na tebe (0 = nikad)

@export_group("What they throw at you")
@export var throw_item_name: String = "hleb"
@export var throw_item_texture: Texture2D   # ako je prazno, koristi se obojeni placeholder
@export var throw_item_color: Color = Color(0.85, 0.6, 0.3)
@export var throw_item_scale: float = 1.6
@export var throw_damage: int = 5
@export var throw_interval: float = 2.2
@export var throw_speed: float = 230.0

@export_group("Reinforcements")
@export var reinforcement_interval: float = 0.0  # 0 = iskljuceno
@export var reinforcement_max: int = 0

@export_group("Map")
@export var random_map: bool = true          # nova prodavnica za svaku partiju; iskljuceno = rucna mapa layout_id
@export var map_size := Vector2i(30, 20)     # u plocicama, najmanje 26 x 18
@export_enum("aisles", "columns", "islands", "mixed", "arena") var map_style: String = "aisles"
@export_range(0.0, 0.25) var shelf_density: float = 0.15  # koliki deo poda su police
@export var floor_color := Color(0.86, 0.85, 0.80)
@export var layout_id: int = 1               # rucna mapa iz ShopMap.LAYOUTS
@export var is_boss: bool = false
@export var boss_hp: int = 400
