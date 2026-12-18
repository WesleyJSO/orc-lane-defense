extends Node
## Autoload "PlayGames": Google Play Games sign-in (cloud save, leaderboards later).
## Uses the godot-play-game-services Android plugin (singleton "GodotPlayGameServices") when it is
## in the build. It is not yet: the plugin needs the game set up in Play Console first
## (Play Games Services project + OAuth client for the release signing key).
## Purchases do not need this: Google Play Billing uses the phone's Google account.

signal status_changed

var signed_in := false
var player_name := ""
var _plugin: Object = null


func _ready() -> void:
	if Engine.has_singleton("GodotPlayGameServices"):
		_plugin = Engine.get_singleton("GodotPlayGameServices")


func available() -> bool:
	return _plugin != null


## Starts sign-in. Returns false when the plugin is not in this build.
func sign_in() -> bool:
	if _plugin == null:
		return false
	_plugin.call("initialize")
	Analytics.event("play_games_sign_in", {})
	return true
