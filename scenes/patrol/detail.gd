extends Node3D
# A shared rounded profile for stamped steel, moulded cases and padded upholstery.
static var profiles={}
static var shade: StandardMaterial3D

func profile(size,radius):
	var key=Vector4(size.x,size.y,size.z,radius)
	if profiles.has(key): return profiles[key]
	var half=size*.5
	var inside=half-Vector3.ONE*radius
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		var u=(axis+1)%3
		var v=(axis+2)%3
		for side in [-1,1]:
			for i in 3:
				for j in 3:
					for xy in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,1),Vector2i(1,1),Vector2i(1,0),Vector2i(0,0)]:
						var p=Vector3.ZERO
						p[axis]=side*half[axis]
						p[u]=[-half[u],-inside[u],inside[u],half[u]][i+xy.x]*side
						p[v]=[-half[v],-inside[v],inside[v],half[v]][j+xy.y]
						var q=p.clamp(-inside,inside)
						var n=(p-q).normalized()
						st.set_normal(n)
						st.add_vertex(q+n*radius)
	st.index()
	profiles[key]=st.commit()
	return profiles[key]

func shadow(parent,at,w,h,opacity=.71):
	if not shade:
		shade=StandardMaterial3D.new()
		shade.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		var mask=GradientTexture2D.new()
		mask.width=96
		mask.height=96
		mask.fill=GradientTexture2D.FILL_RADIAL
		mask.fill_from=Vector2(.5,.5)
		mask.fill_to=Vector2(1,.5)
		mask.gradient=Gradient.new()
		mask.gradient.offsets=PackedFloat32Array([0,.42,1])
		mask.gradient.colors=PackedColorArray([Color("080907ff"),Color("080907ce"),Color("08090700")])
		shade.albedo_texture=mask
	var n=MeshInstance3D.new()
	n.mesh=PlaneMesh.new()
	n.mesh.size=Vector2(w,h)
	n.position=at
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override=shade.duplicate()
	n.material_override.albedo_color.a=opacity
	parent.add_child(n)
	return n

# Props share a nine-region diffuse atlas. Insets keep neighbouring swatches out of the mip chain.
var swatches={}
func fabric(tile,tint="ffffff"):
	var key=str(tile,tint)
	if swatches.has(key): return swatches[key]
	var m=StandardMaterial3D.new()
	m.albedo_texture=preload("res://scenes/patrol/props.jpg")
	m.albedo_color=Color(tint)
	m.vertex_color_use_as_albedo=true
	m.uv1_scale=Vector3(.32,.32,1.)
	m.uv1_offset=Vector3((tile%3)/3.+.007,floorf(tile/3.)/3.+.007,0.)
	m.roughness=.91
	m.metallic_specular=.13
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	swatches[key]=m
	return m

func panel(parent,at,w,h,tile):
	var n=MeshInstance3D.new()
	parent.add_child(n)
	n.mesh=QuadMesh.new()
	n.mesh.size=Vector2(w,h)
	n.position=at
	n.material_override=fabric(tile)
	return n

func cable(parent,points,r=.009):
	var curve=Curve3D.new()
	for i in points.size():
		var tangent=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)])*.17
		curve.add_point(points[i],-tangent,tangent)
	var tube_mesh=TubeTrailMesh.new()
	tube_mesh.radius=r
	tube_mesh.radial_steps=6
	tube_mesh.sections=points.size()*3
	tube_mesh.section_rings=1
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var old=[]
	for j in tube_mesh.sections+1:
		var frame=curve.sample_baked_with_rotation(curve.get_baked_length()*j/tube_mesh.sections,true)
		var ring=[]
		for k in 6:
			var a=k*TAU/6.
			ring.append(frame*Vector3(cos(a)*r,sin(a)*r,0))
		if j>0:
			for k in 6:
				for point in [old[k],old[k-1],ring[k],ring[k],old[k-1],ring[k-1]]: st.add_vertex(point)
		old=ring
	st.generate_normals()
	var wire=MeshInstance3D.new()
	wire.mesh=st.commit()
	wire.material_override=StandardMaterial3D.new()
	wire.material_override.albedo_color=Color("1c1a17")
	wire.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
	parent.add_child(wire)
