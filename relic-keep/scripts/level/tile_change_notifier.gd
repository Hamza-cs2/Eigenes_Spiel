class_name TileChangeNotifier
extends TileMapLayer
## R7: set on a room's logical "Tiles" layer at runtime (RegionTiles.attach). Reports changed cells
## (seal/unseal, crumbling platforms, ...) so the render-only RegionTiles layer can follow.

signal cells_changed(coords: Array[Vector2i])


func _update_cells(coords: Array[Vector2i], _forced_cleanup: bool) -> void:
	if not coords.is_empty():
		cells_changed.emit(coords)
