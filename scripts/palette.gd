class_name Palette
extends RefCounted

## Single source of truth for the Rocks cassette-futurism palette.
## Keep new art inside WHITE / ORANGE / GRAY / BLACK, except crystal green and cave water blue.

const WHITE := Color("F3EEE4")
const BONE := Color("E8DCC4")
const ORANGE := Color("E36B12")
const ORANGE_DIM := Color("A34A0C")
const AMBER := Color("C9842A")
const GREEN := Color("3F9A4C")
const GREEN_DIM := Color("246B32")
const WATER_DEEP := Color("1E5A9A")
const WATER := Color("2F7FD4")
const WATER_LIGHT := Color("7EB6EA")
const CONCRETE := Color("8D8982")
const GRAY := Color("6A6E72")
const GUNMETAL := Color("3E4448")
const SLATE := Color("24282C")
const BLACK := Color("0A0A0B")
const VOID := Color("050506")

const HEX := {
	"WHITE": "F3EEE4",
	"BONE": "E8DCC4",
	"ORANGE": "E36B12",
	"ORANGE_DIM": "A34A0C",
	"AMBER": "C9842A",
	"GREEN": "3F9A4C",
	"GREEN_DIM": "246B32",
	"WATER_DEEP": "1E5A9A",
	"WATER": "2F7FD4",
	"WATER_LIGHT": "7EB6EA",
	"CONCRETE": "8D8982",
	"GRAY": "6A6E72",
	"GUNMETAL": "3E4448",
	"SLATE": "24282C",
	"BLACK": "0A0A0B",
	"VOID": "050506",
}


static func with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)
