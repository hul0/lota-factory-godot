extends Node
class_name BookCatalog

enum BookTier {
	NCERT,
	MODULE,
	PYQ,
	REFERENCE_TOME,
}

const BOOKS := {
	BookTier.NCERT: {
		"tier": BookTier.NCERT,
		"id": "ncert",
		"title": "NCERT Basics",
		"kp": 10,
		"read_time": 1.2,
		"respawn_time": 5.0,
		"color": Color(0.18, 0.72, 0.68),
		"spine_color": Color(0.95, 0.97, 0.96),
		"size": Vector3(0.36, 0.08, 0.48),
	},
	BookTier.MODULE: {
		"tier": BookTier.MODULE,
		"id": "module",
		"title": "Coaching Module",
		"kp": 18,
		"read_time": 2.0,
		"respawn_time": 7.5,
		"color": Color(0.96, 0.52, 0.18),
		"spine_color": Color(1.0, 0.93, 0.82),
		"size": Vector3(0.40, 0.11, 0.52),
	},
	BookTier.PYQ: {
		"tier": BookTier.PYQ,
		"id": "pyq",
		"title": "PYQ Archive",
		"kp": 28,
		"read_time": 2.6,
		"respawn_time": 9.5,
		"color": Color(0.56, 0.34, 0.88),
		"spine_color": Color(0.95, 0.91, 1.0),
		"size": Vector3(0.42, 0.13, 0.54),
	},
	BookTier.REFERENCE_TOME: {
		"tier": BookTier.REFERENCE_TOME,
		"id": "reference_tome",
		"title": "Reference Tome",
		"kp": 45,
		"read_time": 3.4,
		"respawn_time": 13.0,
		"color": Color(0.95, 0.76, 0.16),
		"spine_color": Color(0.35, 0.22, 0.08),
		"size": Vector3(0.46, 0.16, 0.58),
	},
}


static func get_book_data(tier: int) -> Dictionary:
	return BOOKS.get(tier, BOOKS[BookTier.NCERT]).duplicate(true)
