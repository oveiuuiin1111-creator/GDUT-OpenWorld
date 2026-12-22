extends RefCounted
## Local geometry and references. Does not accept object encoding or scripts.
var file: FileAccess
var info: Dictionary
var end: int

func open(path: String, tag: String) -> bool:
	file = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_buffer(4).get_string_from_ascii() != tag:
		return false
	end = file.get_32()
	if end < 8 or end >= file.get_length():
		return false
	file.seek(end)
	var parser := JSON.new()
	if parser.parse(file.get_buffer(file.get_length() - end).get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return false
	info = parser.data
	return true

func read(ref: Array) -> PackedByteArray:
	var off := int(ref[0])
	var size := int(ref[1])
	if off < 8 or size < 0 or off + size > end:
		push_error("Invalid campus buffer")
		return PackedByteArray()
	file.seek(off)
	return file.get_buffer(size)

func vector(ref: Array, type: int, stride: int) -> Variant:
	# Numeric arrays from our offline converter. The header is fixed here, never taken from disk.
	assert(type == TYPE_PACKED_VECTOR3_ARRAY or type == TYPE_PACKED_VECTOR2_ARRAY or type == TYPE_PACKED_COLOR_ARRAY)
	var b := PackedByteArray()
	b.resize(8)
	b.encode_u32(0, type)
	b.encode_u32(4, int(ref[1]) / stride)
	b.append_array(read(ref))
	return bytes_to_var(b)

func arrays(g: Dictionary) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vector(g.p, TYPE_PACKED_VECTOR3_ARRAY, 12)
	a[Mesh.ARRAY_NORMAL] = vector(g.n, TYPE_PACKED_VECTOR3_ARRAY, 12)
	a[Mesh.ARRAY_INDEX] = read(g.i).to_int32_array()
	if g.has("u"):
		a[Mesh.ARRAY_TEX_UV] = vector(g.u, TYPE_PACKED_VECTOR2_ARRAY, 8)
	if g.has("c"):
		a[Mesh.ARRAY_COLOR] = vector(g.c, TYPE_PACKED_COLOR_ARRAY, 16)
	if g.has("bones"):
		a[Mesh.ARRAY_BONES] = read(g.bones).to_int32_array()
		a[Mesh.ARRAY_WEIGHTS] = read(g.weights).to_float32_array()
	return a

func mesh(g: Dictionary) -> ArrayMesh:
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(g))
	return surface

func gpu_texture(index:int,compact:bool)->ImageTexture:
	var desc:Array=info.images[index][1 if compact else 0]
	var b:=read(desc)
	if int(desc[5])>=0:b=b.decompress(int(desc[6]),int(desc[5]) as FileAccess.CompressionMode)
	if b.size()!=int(desc[6]):return null
	var image:=Image.create_from_data(int(desc[2]),int(desc[3]),true,int(desc[4]) as Image.Format,b)
	if not image or image.is_empty():return null
	# A desktop mobile-renderer preview may lack ETC2. Use the same mip chain in software.
	if compact and not OS.has_feature("mobile") and image.is_compressed():
		if image.decompress()!=OK:return null
	return ImageTexture.create_from_image(image)

func texture(index: int, shrink: int = 0) -> Texture2D:
	var desc: Dictionary = info.images[index]
	var image := Image.new()
	var stream := read(desc.ref)
	var status := image.load_jpg_from_buffer(stream) if desc.format == "jpg" else image.load_png_from_buffer(stream)
	if status != OK:
		push_error("Texture failed %d" % index)
		return null
	if shrink > 0 and image.get_width() > 256:
		image.resize(maxi(1, image.get_width() >> shrink), maxi(1, image.get_height() >> shrink),Image.INTERPOLATE_BILINEAR)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
