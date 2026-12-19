extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var packed := load("res://scenes/main_apartment.tscn") as PackedScene
	var inst := packed.instantiate()
	root.add_child(inst)
	await process_frame
	await process_frame
	var found=[]
	for n in inst.find_children("*", "Node3D", true, false):
		var nm=n.name.to_lower()
		if "fan" in nm or "ceiling" in nm or "bulb" in nm or "lamp" in nm or "living" in nm or "couch" in nm or "sofa" in nm:
			found.append({"name":str(n.name),"type":n.get_class(),"pos":str(n.global_position),"scale":str(n.global_transform.basis.get_scale())})
	print("FAN_NODES="+JSON.stringify(found))
	var g=FileAccess.get_file_as_string("res://scripts/apartment_generator.gd")
	var p=FileAccess.get_file_as_string("res://scripts/psx_post_process.gd")
	print("AMBIENT_CODE="+str(g.find("func _build_world_environment")))
	print("POST_CODE="+p)
	quit()
