class_name Pal
extends RefCounted
## Tiny Train Town palette. The four blueprint tokens are STEEL, BRASS, MINT
## and LINEN; everything else is derived to sit with them. Each item also has
## its own symbol, so nothing depends on colour alone.

const STEEL := Color("3B5166")
const BRASS := Color("F0B86F")
const MINT := Color("9AC9B1")
const LINEN := Color("F6EAD7")

const INK := Color("2C3B4A")
const INK_SOFT := Color("617385")
const STEEL_DEEP := Color("2A3B4B")
const STEEL_PALE := Color("C9D3DC")
const BRASS_DEEP := Color("C98E43")
const BRASS_PALE := Color("FBE6C6")
const MINT_DEEP := Color("5F9E84")
const MINT_PALE := Color("DCEFE5")
const LINEN_DEEP := Color("E5D3B8")
const CORAL := Color("E0735E")
const WOOD := Color("A47450")
const WOOD_DEEP := Color("7A5438")
const SKY := Color("CFE6EE")
const SKY_LOW := Color("F3EAD8")
const GRASS := Color("A9CF8A")
const GRASS_DEEP := Color("7FAE66")
const SEA := Color("7DB8CF")
const WHITE := Color("FFFFFF")
const SHADOW := Color("1F2C38")
const GOLD := Color("F2B33D")

const ITEM := {"water": Color("5AA3D6"), "coal": Color("4A4F57"), "wheat": Color("E2B654"), "bread": Color("C27A3E"), "coins": GOLD}


static func item(id: String) -> Color:
	return ITEM.get(id, INK)


static func ui() -> Dictionary:
	return {
		"bg": LINEN,
		"surface": WHITE.lerp(LINEN, 0.45),
		"surface_alt": MINT_PALE,
		"primary": BRASS,
		"on_primary": INK,
		"accent": MINT,
		"on_accent": INK,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL,
		"success": MINT_DEEP,
		"outline": Color(INK.r, INK.g, INK.b, 0.18),
	}
