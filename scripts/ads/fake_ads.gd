class_name FakeAds
extends RefCounted
## The in-universe ad provider: plays an AdPlayer card over the desk.
## A real network's provider needs the same two methods.

func ready_for(ads: Node) -> bool:
	return is_instance_valid(ads.host)

func play(ads: Node, brand_id: String, mode: String, done: Callable) -> void:
	var player := AdPlayer.new()
	player.setup(ads.host, ads.brand(brand_id), mode, done)
	ads.host.overlay.add_child(player)
