extends Node
## Autoload "Ads": one place for every ad. Prototype = stub (fake 2-second ad).
## The real AdMob backend goes in at launch, behind this same interface.

var pausing := false   # an ad over a running battle: BattleView and Events wait for it


## Shows a rewarded ad for `placement`. on_done(rewarded: bool) is always called once.
## With "Remove ads" bought, the reward comes at once, without an ad.
func show_rewarded(placement: String, on_done: Callable) -> void:
	if Game.no_ads():
		Game.mission_add("ads")
		on_done.call(true)
		return
	Analytics.event("ad_rewarded_shown", {"placement": placement})
	await get_tree().create_timer(2.0).timeout
	Game.mission_add("ads")
	on_done.call(true)


## Fixed banner at the bottom of the screen (main.gd keeps room for it). Stub until launch.
func show_banner() -> void:
	Analytics.event("ad_banner_shown")
