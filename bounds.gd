extends RefCounted
## West Seven. Room-local broad phase boxes for the paired frames, window wall and furnishing.
const BOXES=[
	[Vector3(-1.735, 1.56, 2.62), Vector3(0.04, 3.12, 5.24)], # Wall linings
	[Vector3(1.735, 1.56, 2.62), Vector3(0.04, 3.12, 5.24)], # Wall linings
	[Vector3(-0.856, 1.56, 5.177), Vector3(1.74, 3.12, 0.146)], # Wall linings
	[Vector3(0.872, 1.56, 5.197), Vector3(1.716, 3.12, 0.106)], # Wall linings
	[Vector3(1.119, 0.789, 4.936), Vector3(0.968, 1.576, 0.41)], # Pale blue lockers
	[Vector3(1.239, 0.9, 1.329), Vector3(0.944, 1.79, 1.99)], # Loft 1
	[Vector3(1.239, 0.9, 3.655), Vector3(0.944, 1.79, 1.99)], # Loft 2
	[Vector3(0.685, 0.885, 2.487), Vector3(0.17, 1.775, 0.419)], # Rounded ladder
	[Vector3(-1.239, 0.9, 1.329), Vector3(0.944, 1.79, 1.99)], # Loft 4
	[Vector3(-1.239, 0.9, 3.655), Vector3(0.944, 1.79, 1.99)], # Loft 3
	[Vector3(-0.685, 0.885, 2.487), Vector3(0.17, 1.775, 0.419)], # Rounded ladder
	[Vector3(0.88299, 0.528, 1.06762), Vector3(0.52282, 1.05, 0.43502)], # Chair 1
	[Vector3(0.86796, 0.528, 3.93969), Vector3(0.54107, 0.929, 0.45848)], # Chair 2
	[Vector3(-0.85398, 0.528, 3.87053), Vector3(0.52797, 1.05, 0.44158)], # Chair 3
	[Vector3(-0.90596, 0.528, 1.00667), Vector3(0.54003, 0.929, 0.45713)], # Chair 4
	[Vector3(-0.721, 0.48, 2.048), Vector3(0.363, 0.966, 0.414)], # Three tier rack
	[Vector3(-0.735, 0.177, 2.94), Vector3(0.235, 0.35, 0.268)], # Shopping bag
	[Vector3(0.799, 0.338, 2.03), Vector3(0.342, 0.664, 0.407)], # Box by ladder
	[Vector3(0.771, 0.254, 1.676), Vector3(0.31027, 0.471, 0.25115)], # Paper shopper
	[Vector3(-0.772, 0.401, 3.563), Vector3(0.32379, 0.526, 0.24739)], # Dark daypack
	[Vector3(-0.575, 1.565, 4.477), Vector3(0.505, 0.891, 0.611)], # Hanging jackets
	[Vector3(-.728, 1.228, 4.947), Vector3(1.417, 2.077, .048)], # Curtain return
]
