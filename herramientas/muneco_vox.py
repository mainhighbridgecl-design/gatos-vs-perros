"""Modelo de vóxeles del muñeco de entrenamiento (mismo que arte/objetos/muneco_entrenamiento*.png).
Usa herramientas/voxel_base.py. muneco(inclinado=0) devuelve un vx.Model; inclinado=1 es la pose de golpe."""
import importlib.util, os
_spec = importlib.util.spec_from_file_location("vx", os.path.join(os.path.dirname(os.path.abspath(__file__)), "voxel_base.py"))
vx = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(vx)
WOOD = (130, 86, 48); WOODD = (104, 68, 38); BURLAP = (178, 140, 92); STRAW = (226, 196, 110); RED = (206, 58, 52); ROPE = (150, 112, 70)


def muneco(inclinado=0):
    m = vx.Model()
    m.box(0, 0, 0, 8, 1, 8, WOODD)      # base
    m.box(3, 1, 3, 2, 8, 2, WOOD)       # poste
    m.box(1, 9, 2, 6, 6, 4, BURLAP)     # cuerpo
    m.box(1, 11, 2, 6, 1, 4, ROPE)      # cuerda
    m.box(-3, 12, 3, 14, 2, 2, WOOD)    # brazos
    m.box(2, 15, 2, 4, 4, 4, STRAW)     # cabeza
    for (x, y) in [(3, 16), (4, 16), (3, 17), (4, 17)]:
        m.put(x, y, 5, RED)             # diana
    if inclinado:
        m.v = {((x + (y - 8) // 4 * inclinado) if y >= 9 else x, y, z): c for (x, y, z), c in m.v.items()}
    return m
