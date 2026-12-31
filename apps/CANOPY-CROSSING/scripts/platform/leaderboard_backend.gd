class_name LeaderboardBackend
extends RefCounted
## Where scores go besides this player's save. The local backend keeps them
## on the device only (the personal leaderboard). A worldwide board later is
## a subclass that overrides these (see docs/LEADERBOARD.md); nothing else in
## the game changes. Nothing here sends anything anywhere.


func kind() -> String:
	return "local"


## Is there a worldwide board to send scores to? (Not yet.)
func online() -> bool:
	return false


## Offer a finished run. A server backend would queue it for upload and set
## the entry's "synced" once the server has it; the local one keeps nothing
## extra (the entry is already in the player's save).
func submit(_entry: Dictionary) -> void:
	pass


## A worldwide top list for a board ("endless" or "endless:<map>"), for a
## future screen. Local: none.
func fetch_top(_board: String, _count: int, _done: Callable) -> void:
	pass
