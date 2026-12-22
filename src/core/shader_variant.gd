class_name ShaderVariant
extends RefCounted
## A second build of a shader for simple graphics. A branch on a uniform costs its samples on
## many drivers even when it is not taken, so the choice is made when the shader is compiled:
## the code asks "#ifdef SIMPLE".

const HEAD: String = "shader_type canvas_item;"

static var _simple: Dictionary[Shader, Shader] = {}


## The shader to draw with under the current setting.
static func current(shader: Shader) -> Shader:
	return simple(shader) if Juice.simple_effects else shader


static func simple(shader: Shader) -> Shader:
	if not _simple.has(shader):
		var variant: Shader = Shader.new()
		variant.code = shader.code.replace(HEAD, HEAD + "\n#define SIMPLE")
		_simple[shader] = variant
	return _simple[shader]
