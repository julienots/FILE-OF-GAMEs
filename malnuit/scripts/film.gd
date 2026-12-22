extends Node3D
var monde
func prologue(): await get_tree().process_frame
func fin(_c): await get_tree().process_frame
