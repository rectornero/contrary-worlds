extends SceneTree
## Screenshot driver: ./run.sh shots "<plan>"  (pictures go to ./shots/)
## Plan items, comma separated:
##   wait:<s>  shot:<name>  time:<hour>  at:<x>:<y> (player to a tile)  face:<dir>  key:<action>
##   give:<item>:<n>  hearts:<id>:<n>  build  sel:<decor id>  tile:<x>:<y>  click  home:<style>  talk:<id>  pick:<i>
##   sleep  newday
## Default plan: the tour used for the PR pictures.

const ORDERS_TOUR := "wait:1.2,key:interact,key:interact,key:interact,key:interact,key:interact,key:interact,wait:0.5,give:wood:40,give:stone:30,give:shard:20,give:lilac:10,give:berry:20,time:10,at:27.5:14.2,face:up,warden:0,wait:2.5,shot:12_warden,close,orders,wait:0.6,shot:13_orders,close,learn,workbench,craft:plank:3,craft:paint:2,wait:0.3,workbench,wait:0.6,shot:14_workbench,close,chip,wait:2.5,shot:15_struck,pick:-1,wait:0.4,pick:-1,wait:0.3,orders,wait:0.6,shot:16_orders_struck,close,time:12.5,at:24.2:12.6,wait:0.3,sit:18.8:12.5,wait:2.5,shot:17_sit_company,pick:-1,stand,stall,wait:0.6,shot:18_stall,close,time:10.5,at:10.5:23.5,wait:1.0,shot:19_mara,time:11,at:23.5:18.5,wait:1.2,shot:20_zephir"
const TOUR := "wait:1.2,shot:01_intro,key:interact,key:interact,key:interact,key:interact,key:interact,key:interact,wait:1,at:21.5:12.2,wait:0.6,shot:02_square,at:24.5:8.6,face:up,wait:0.4,key:interact,wait:0.4,shot:03_gather,give:wood:30,give:stone:30,give:shard:12,give:lilac:10,give:berry:10,hearts:nero:1,hearts:charlotte:2,hearts:laura:1,talk:nero,wait:2.5,shot:04_talk,pick:0,wait:0.3,pick:0,wait:2.5,shot:05_gift,pick:1,build,wait:0.8,home:sn_chestra_house_organ_chimney,sel:bench,tile:24:23,click,sel:cafe,tile:25:26,click,sel:lamp,tile:21:24,click,sel:orange,tile:27:22,click,sel:cart,tile:22:26,click,sel:spire,tile:20:23,click,sel:stones,tile:21:22,click,sel:piano,tile:25:25,tile:24:25,wait:0.6,shot:06_build,key:cancel,key:cancel,at:21.5:21.4,face:down,wait:1.2,shot:07_home_day,time:19.2,wait:0.8,shot:08_dusk,time:22.5,wait:0.8,shot:09_night,at:21.5:12.5,wait:0.8,shot:10_square_night,key:bag,wait:0.5,shot:11_bag"

func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var G = root.get_node("Game")
	G.saving = false
	await process_frame
	await process_frame
	var plan: String = TOUR
	for a in OS.get_cmdline_user_args():
		if a == "orders":
			plan = ORDERS_TOUR
		elif a != "" and not a.begins_with("--"):
			plan = a
	var out := ProjectSettings.globalize_path("res://shots/")
	DirAccess.make_dir_recursive_absolute(out)
	for step in plan.split(","):
		var p := step.split(":")
		match p[0]:
			"wait":
				await create_timer(float(p[1])).timeout
			"shot":
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_viewport().get_texture().get_image().save_png(out + p[1] + ".png")
				print("shot ", p[1])
			"time":
				G.minute = float(p[1]) * 60.0
				for id in main.npcs:
					main.npcs[id].settle()
			"at":
				main.player.global_position = Vector2(float(p[1]), float(p[2])) * Data.TILE
				main.cam.global_position = main.player.global_position + Vector2(0, -30)
				main.cam.reset_smoothing()
			"face":
				main.player.facing = p[1]
				main.player.step(Vector2.ZERO)
			"key":
				var ev := InputEventAction.new()
				ev.action = p[1]
				ev.pressed = true
				Input.parse_input_event(ev)
				await create_timer(0.25).timeout
				var ev2 := InputEventAction.new()
				ev2.action = p[1]
				ev2.pressed = false
				Input.parse_input_event(ev2)
				await process_frame
			"give":
				G.add(p[1], int(p[2]))
			"hearts":
				G.friends[p[1]] = int(p[2]) * G.POINTS_PER_HEART
				G.changed.emit()
			"talk":
				var n = main.npcs[p[1]]
				n.settle()
				main.player.global_position = n.global_position + Vector2(-56, 20)
				n.global_position = main.player.global_position + Vector2(56, -20)
				main.cam.reset_smoothing()
				main.talk(p[1])
			"pick":
				await create_timer(0.3).timeout
				main.hud.talk_text.visible_ratio = 1.0
				main.hud._show_choices()
				main.hud._open_guard = 0.0
				main.hud._pick(int(p[1]))
			"build":
				main.enter_build()
			"home":
				main._pick_home(p[1])
			"sel":
				main._pick_decor(p[1])
			"tile":
				main.build_tile = Vector2i(int(p[1]), int(p[2]))
			"click":
				main.build_click()
			"sleep":
				main.sleep_now()
			"orders":
				main.show_orders()
			"workbench":
				main.show_workbench()
			"stall":
				main.show_stall()
			"close":
				main.hud.close_page()
				main.hud.close_talk()
			"chip":
				G.chip_in()
			"learn":
				for r in Data.RECIPES:
					if not r in G.known:
						G.known.append(r)
			"craft":
				for i in int(p[2]):
					G.craft(p[1])
			"sit":
				main.player.global_position = Vector2(float(p[1]), float(p[2])) * Data.TILE
				main.cam.reset_smoothing()
				main.sit({"pos": main.player.global_position}, "assigned")
			"stand":
				main.stand_up()
			"warden":
				main.current = {"kind": "warden", "i": int(p[1])}
				main._warden_talk()
	quit()
