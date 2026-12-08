import random, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

SS = 2            # supersample
S = 8 * SS        # cube size
A, B = S * 0.866, S * 0.5


class Model:
    def __init__(self):
        self.v = {}

    def box(self, x, y, z, w, h, d, col):
        for i in range(x, x + w):
            for j in range(y, y + h):
                for k in range(z, z + d):
                    self.v[(i, j, k)] = col

    def put(self, x, y, z, col):
        self.v[(x, y, z)] = col

    def paint(self, x, y, z, w, h, d, col):
        """recolor only existing voxels"""
        for i in range(x, x + w):
            for j in range(y, y + h):
                for k in range(z, z + d):
                    if (i, j, k) in self.v: self.v[(i, j, k)] = col


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c)


def render(m, seed=0):
    rnd = random.Random(seed)
    pts = []
    for (x, y, z) in m.v:
        pts += [((x - z) * A, (x + z) * B - y * S), ((x + 1 - z - 1) * A, 0)]
    xs = [(x - z) * A for (x, y, z) in m.v]
    ys = [(x + z) * B - y * S for (x, y, z) in m.v]
    minx, maxx = min(xs) - 2 * A, max(xs) + 2 * A
    miny, maxy = min(ys) - 2 * S, max(ys) + 2 * S
    Wc, Hc = int(maxx - minx) + 4, int(maxy - miny) + 4
    ox, oy = -minx + 2, -miny + 2
    img = Image.new("RGBA", (Wc, Hc), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    P = lambda x, y, z: (ox + (x - z) * A, oy + (x + z) * B - y * S)
    for (x, y, z) in sorted(m.v, key=lambda p: (p[0] + p[1] + p[2], p[1])):
        c = m.v[(x, y, z)]
        n = 1 + rnd.uniform(-0.04, 0.04)
        if (x, y + 1, z) not in m.v:
            col = shade(c, 1.0 * n)
            poly = [P(x, y + 1, z), P(x + 1, y + 1, z), P(x + 1, y + 1, z + 1), P(x, y + 1, z + 1)]
            d.polygon(poly, fill=col, outline=shade(col, 0.88))
        if (x + 1, y, z) not in m.v:
            col = shade(c, 0.66 * n)
            poly = [P(x + 1, y, z), P(x + 1, y, z + 1), P(x + 1, y + 1, z + 1), P(x + 1, y + 1, z)]
            d.polygon(poly, fill=col, outline=shade(col, 0.88))
        if (x, y, z + 1) not in m.v:
            col = shade(c, 0.84 * n)
            poly = [P(x, y, z + 1), P(x + 1, y, z + 1), P(x + 1, y + 1, z + 1), P(x, y + 1, z + 1)]
            d.polygon(poly, fill=col, outline=shade(col, 0.88))
    # silhouette outline
    a = np.array(img); al = a[:, :, 3] > 0
    pad = np.pad(al, 3); nb = np.zeros_like(al)
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            if dx * dx + dy * dy <= 9: nb |= pad[3 + dy:3 + dy + al.shape[0], 3 + dx:3 + dx + al.shape[1]]
    a[nb & ~al] = (30, 22, 30, 255)
    img = Image.fromarray(a)
    return img.resize((img.width // SS, img.height // SS), Image.LANCZOS)

# ---------------------------------------------------------------- character builder

PINK = (236, 150, 160); WHITE = (250, 250, 250); BLACK = (24, 20, 24); GOLD = (236, 190, 70); STEEL = (190, 196, 210)
WOOD = (130, 86, 48); DIRT = (130, 92, 60); GRASS = (100, 178, 80)


def platform(m):
    m.box(-3, -3, -2, 19, 2, 16, DIRT)
    m.box(-3, -1, -2, 19, 1, 16, GRASS)
    rnd = random.Random(len(m.v))
    for _ in range(14):
        m.put(rnd.randint(-3, 15), -1, rnd.randint(-2, 13), (86, 160, 70))


def biped(m, fur, light, outfit, outfit_d, eye, kind="cat", ears="cat", big=0, muzzle=None):
    fw = big  # extra width
    # legs
    m.box(2, 0, 3, 3, 4, 3, outfit_d); m.box(7 + fw, 0, 3, 3, 4, 3, outfit_d)
    m.box(2, 0, 3, 3, 1, 3, fur); m.box(7 + fw, 0, 3, 3, 1, 3, fur)
    # body
    m.box(1, 4, 2, 10 + fw, 7, 5, outfit)
    m.box(1, 4, 2, 10 + fw, 1, 5, outfit_d)       # belt
    # arms
    m.box(-1, 5, 3, 2, 6, 3, outfit); m.box(11 + fw, 5, 3, 2, 6, 3, outfit)
    m.box(-1, 4, 3, 2, 2, 3, fur); m.box(11 + fw, 4, 3, 2, 2, 3, fur)
    # head
    m.box(0, 11, 1, 12 + fw, 9, 9, fur)
    mz = muzzle or light
    hx = (12 + fw) // 2
    if kind == "cat":
        m.box(hx - 2, 12, 10, 4, 3, 1, mz)
        m.box(hx - 1, 14, 10, 2, 1, 1, PINK)
        m.put(hx - 1, 12, 10, (60, 40, 46)); m.put(hx, 12, 10, (60, 40, 46))
    else:
        m.box(hx - 2, 11, 10, 4, 4, 3, mz)
        m.box(hx - 1, 14, 12, 2, 1, 1, BLACK)
        m.box(hx - 2, 11, 12, 4, 1, 1, (60, 40, 46))
    # eyes
    for ex in (2, 8 + fw):
        m.box(ex, 15, 9, 2, 2, 1, eye)
        m.put(ex, 16, 9, WHITE); m.put(ex + 1, 15, 9, BLACK)
    # ears
    if ears == "cat":
        m.box(0, 20, 4, 3, 2, 3, fur); m.box(9 + fw, 20, 4, 3, 2, 3, fur)
        m.put(1, 22, 5, fur); m.put(10 + fw, 22, 5, fur)
        m.box(1, 20, 7, 1, 2, 1, PINK); m.box(10 + fw, 20, 7, 1, 2, 1, PINK)
    elif ears == "big":
        m.box(-1, 20, 4, 4, 3, 2, fur); m.box(9 + fw, 20, 4, 4, 3, 2, fur)
        m.box(0, 23, 4, 2, 2, 2, fur); m.box(10 + fw, 23, 4, 2, 2, 2, fur)
        m.box(0, 20, 6, 2, 4, 1, PINK); m.box(10 + fw, 20, 6, 2, 4, 1, PINK)
    elif ears == "flop":
        m.box(-2, 13, 3, 2, 7, 4, light if False else shade(fur, 0.8)); m.box(12 + fw, 13, 3, 2, 7, 4, shade(fur, 0.8))
    elif ears == "longflop":
        m.box(-2, 11, 3, 2, 9, 4, shade(fur, 0.8)); m.box(12 + fw, 11, 3, 2, 9, 4, shade(fur, 0.8))
    elif ears == "up":
        m.box(0, 20, 4, 3, 3, 2, fur); m.box(9 + fw, 20, 4, 3, 3, 2, fur)
        m.box(1, 23, 4, 1, 2, 2, fur); m.box(10 + fw, 23, 4, 1, 2, 2, fur)
        m.box(1, 20, 6, 1, 3, 1, (70, 50, 50)); m.box(10 + fw, 20, 6, 1, 3, 1, (70, 50, 50))
    # tail
    if kind == "cat":
        for (tx, ty) in [(12, 6), (13, 7), (14, 8), (14, 9), (14, 10), (15, 11), (15, 12)]:
            m.put(tx + fw, ty, 2, fur)
    else:
        for (tx, ty) in [(12, 7), (13, 8), (14, 9), (14, 10)]:
            m.box(tx + fw, ty, 2, 1, 1, 2, fur)


def staff(m, x, orb, top=19):
    m.box(x, 0, 6, 1, top, 1, WOOD)
    m.box(x - 1, top, 5, 3, 1, 3, GOLD)
    m.box(x - 1, top + 1, 5, 3, 3, 3, orb)


# ---------------------------------------------------------------- cats

def maine_coon():
    m = Model(); platform(m)
    fur, light = (176, 112, 60), (236, 214, 176)
    biped(m, fur, light, STEEL, (120, 124, 140), (90, 170, 80), big=1)
    for y in (13, 17, 19): m.paint(0, y, 1, 13, 1, 9, (128, 78, 40))     # tabby stripes
    m.box(-1, 10, 1, 15, 3, 10, (214, 170, 110))                          # mane
    m.box(1, 10, 11, 11, 1, 1, (214, 170, 110))
    m.put(1, 22, 5, (60, 40, 30)); m.put(11, 22, 5, (60, 40, 30))          # ear tufts
    m.box(2, 8, 7, 9, 2, 1, (196, 60, 56))                                 # red sash
    # sword in right hand
    m.box(14, 3, 5, 1, 3, 1, WOOD); m.box(14, 6, 4, 1, 1, 3, GOLD); m.box(14, 7, 5, 1, 9, 1, (226, 230, 240))
    # shield
    m.box(-2, 4, 6, 4, 7, 1, (150, 96, 54)); m.box(-1, 5, 7, 2, 5, 1, (196, 60, 56)); m.put(-1, 7, 8, GOLD); m.put(0, 7, 8, GOLD)
    return m


def esfinge():
    m = Model(); platform(m)
    skin, light = (206, 172, 170), (226, 198, 196)
    biped(m, skin, light, (110, 64, 170), (80, 44, 130), (120, 200, 230), ears="big")
    for (x, y) in [(2, 18), (3, 19), (9, 18), (8, 19), (5, 18), (6, 18)]: m.put(x, y, 9, GOLD)   # tattoos
    m.box(1, 10, 6, 10, 1, 2, GOLD)                                        # gold collar
    m.box(3, 5, 7, 6, 4, 1, (90, 50, 150)); m.box(5, 6, 8, 2, 2, 1, GOLD)  # robe front + gem
    m.box(3, 20, 5, 6, 1, 3, GOLD); m.put(5, 21, 6, (80, 220, 200)); m.put(6, 21, 6, (80, 220, 200))
    staff(m, 13, (170, 110, 255), 20)
    return m


def mau():
    m = Model(); platform(m)
    fur, light = (190, 192, 196), (236, 236, 236)
    biped(m, fur, light, (84, 140, 70), (60, 104, 50), (150, 200, 80))
    rnd = random.Random(3)
    for _ in range(26):
        x, y, z = rnd.randint(0, 11), rnd.randint(11, 19), rnd.choice([9, 1])
        if (x, y, z) in m.v and m.v[(x, y, z)] == fur: m.put(x, y, z, (80, 80, 90))
    for _ in range(10):
        x, y = rnd.randint(0, 11), rnd.randint(11, 19); m.paint(11, y, rnd.randint(1, 9), 1, 1, 1, (80, 80, 90))
    m.box(1, 9, 7, 10, 1, 1, (120, 80, 46))                                 # strap
    # bow
    for i, y in enumerate(range(3, 18)):
        zz = 7 + (1 if 6 <= y <= 14 else 0)
        m.put(14, y, zz, (140, 92, 50))
    m.box(14, 4, 6, 1, 13, 1, (240, 240, 240))
    m.box(-2, 9, 1, 2, 7, 2, (120, 80, 46)); m.box(-2, 16, 1, 2, 2, 2, (230, 90, 80))   # quiver
    return m


def angora():
    m = Model(); platform(m)
    fur, light = (246, 244, 238), (255, 255, 255)
    biped(m, fur, light, (244, 234, 210), (214, 196, 160), (230, 170, 60))
    m.box(-1, 12, 0, 14, 7, 11, fur)                                          # fluffy cheeks
    m.box(2, 15, 11, 2, 2, 1, (230, 170, 60)); m.put(2, 16, 11, WHITE); m.put(3, 15, 11, BLACK)
    m.box(8, 15, 11, 2, 2, 1, (230, 170, 60)); m.put(8, 16, 11, WHITE); m.put(9, 15, 11, BLACK)
    m.box(4, 12, 11, 4, 3, 1, light); m.box(5, 14, 11, 2, 1, 1, PINK)
    m.box(0, 10, 2, 12, 2, 6, (47, 158, 148)); m.box(-1, 9, 2, 14, 1, 6, (47, 158, 148))     # teal mantle
    m.box(5, 10, 8, 2, 2, 1, GOLD)
    m.box(-1, 19, 1, 14, 1, 10, (47, 158, 148)); m.put(6, 19, 11, GOLD); m.put(5, 19, 11, GOLD)
    staff(m, 14, (110, 240, 220), 19)
    return m


def gato_negro():
    m = Model(); platform(m)
    fur, light = (44, 40, 52), (70, 66, 80)
    biped(m, fur, light, (60, 44, 80), (40, 30, 56), (250, 210, 60), muzzle=(64, 60, 74))
    m.box(0, 10, 2, 12, 2, 8, (196, 50, 56)); m.box(9, 6, 7, 2, 4, 1, (196, 50, 56))   # red scarf
    m.box(1, 6, 7, 10, 1, 1, (120, 80, 46))
    m.box(14, 2, 5, 1, 2, 1, WOOD); m.box(14, 4, 5, 1, 5, 1, (230, 230, 240))            # daggers
    m.box(-2, 2, 6, 1, 2, 1, WOOD); m.box(-2, 4, 6, 1, 5, 1, (230, 230, 240))
    return m


def siames():
    m = Model(); platform(m)
    fur, light, pt = (236, 222, 196), (246, 238, 220), (90, 64, 50)
    biped(m, fur, light, (230, 130, 50), (190, 96, 34), (90, 160, 240), muzzle=pt)
    m.paint(3, 11, 9, 6, 5, 1, pt); m.box(4, 12, 10, 4, 3, 1, pt); m.box(5, 14, 10, 2, 1, 1, (60, 40, 40))
    for (ex) in (2, 8):
        m.box(ex, 15, 9, 2, 2, 1, (90, 160, 240)); m.put(ex, 16, 9, WHITE); m.put(ex + 1, 15, 9, BLACK)
    m.paint(0, 20, 4, 12, 3, 3, pt); m.box(1, 20, 7, 1, 2, 1, PINK); m.box(10, 20, 7, 1, 2, 1, PINK)
    m.paint(-1, 4, 3, 2, 2, 3, pt); m.paint(11, 4, 3, 2, 2, 3, pt); m.paint(2, 0, 3, 9, 1, 3, pt)
    for (tx, ty) in [(12, 6), (13, 7), (14, 8), (14, 9), (14, 10), (15, 11), (15, 12)]: m.put(tx, ty, 2, pt)
    m.box(0, 18, 1, 12, 1, 9, (210, 50, 50)); m.box(-1, 17, 4, 1, 3, 1, (210, 50, 50))     # headband
    m.box(-1, 5, 3, 2, 1, 3, WHITE); m.box(11, 5, 3, 2, 1, 3, WHITE)                       # hand wraps
    m.box(1, 6, 7, 10, 1, 1, (40, 30, 30))
    return m

# ---------------------------------------------------------------- dogs

def mastin():
    m = Model(); platform(m)
    fur, light = (54, 42, 40), (186, 130, 70)
    biped(m, fur, light, (90, 90, 104), (60, 60, 72), (140, 90, 40), kind="dog", ears="flop", big=2)
    m.box(-2, 9, 0, 18, 4, 12, (70, 56, 50))                                  # huge mane
    m.box(-1, 13, 0, 16, 3, 2, (70, 56, 50))
    m.put(3, 17, 9, light); m.put(10, 17, 9, light)                           # tan brows
    m.box(1, 6, 7, 12, 2, 1, (60, 60, 72)); m.box(3, 7, 8, 8, 1, 1, (200, 200, 214))
    # big shield + hammer
    m.box(-3, 2, 6, 5, 9, 1, (110, 112, 126)); m.box(-2, 3, 7, 3, 7, 1, (140, 142, 156)); m.box(-1, 6, 8, 1, 1, 1, GOLD)
    m.box(16, 0, 6, 1, 14, 1, WOOD); m.box(15, 14, 5, 3, 3, 3, (120, 120, 134))
    return m


def golden():
    m = Model(); platform(m)
    fur, light = (226, 170, 84), (244, 210, 150)
    biped(m, fur, light, (70, 140, 80), (50, 104, 60), (110, 70, 40), kind="dog", ears="flop")
    m.box(1, 6, 7, 10, 3, 1, (90, 160, 96)); m.box(5, 7, 8, 2, 1, 1, (240, 232, 210))
    m.box(13, 0, 6, 1, 18, 1, (240, 232, 210)); m.box(12, 18, 5, 3, 2, 3, (240, 232, 210))   # bone staff
    m.box(12, 20, 6, 3, 2, 1, (110, 200, 90)); m.put(13, 22, 6, (110, 200, 90))             # leaf
    return m


def labrador():
    m = Model(); platform(m)
    fur, light = (116, 74, 48), (150, 100, 66)
    biped(m, fur, light, (60, 110, 190), (44, 80, 150), (220, 170, 60), kind="dog", ears="flop")
    for i in range(5): m.box(1 + i * 2, 9 - i, 7, 2, 1, 1, (240, 232, 210))                # bone bandolier
    m.box(14, 4, 5, 1, 1, 3, (240, 232, 210)); m.box(14, 3, 4, 1, 3, 1, (240, 232, 210)); m.box(14, 3, 8, 1, 3, 1, (240, 232, 210))
    return m


def beagle():
    m = Model(); platform(m)
    fur, light = (176, 110, 56), (250, 248, 240)
    biped(m, fur, light, (140, 110, 70), (100, 78, 50), (60, 40, 30), kind="dog", ears="longflop")
    m.box(4, 11, 9, 4, 9, 1, light)                                           # white blaze
    m.box(1, 10, 2, 10, 1, 6, (40, 36, 36))                                   # black saddle hint
    m.box(0, 10, 2, 12, 1, 7, (230, 200, 60))                                 # yellow scarf
    m.box(14, 2, 5, 1, 2, 1, WOOD); m.box(14, 4, 5, 1, 4, 1, (230, 230, 240))
    m.box(-2, 3, 6, 2, 3, 2, (250, 220, 120))                                 # lantern
    return m


def rottweiler():
    m = Model(); platform(m)
    fur, light = (36, 32, 34), (176, 104, 50)
    biped(m, fur, light, (36, 32, 34), (176, 50, 50), (120, 70, 30), kind="dog", ears="flop", big=1)
    m.box(3, 5, 7, 7, 5, 1, light)                                            # tan chest
    m.put(3, 17, 9, light); m.put(9, 17, 9, light)
    m.box(0, 10, 2, 13, 1, 8, (60, 56, 60))
    for x in range(1, 13, 2): m.put(x, 11, 10, (220, 220, 230))               # spiked collar
    m.box(15, 0, 6, 1, 16, 1, WOOD); m.box(15, 12, 7, 1, 5, 3, (200, 204, 216)); m.box(15, 13, 10, 1, 3, 1, (200, 204, 216))
    return m


def pastor():
    m = Model(); platform(m)
    fur, light = (200, 140, 70), (226, 180, 110)
    biped(m, fur, light, (44, 60, 110), (30, 40, 80), (110, 70, 40), kind="dog", ears="up", muzzle=(40, 34, 34))
    m.paint(0, 18, 1, 12, 2, 9, (40, 34, 34))                                 # dark top of head
    m.box(1, 8, 7, 10, 1, 1, GOLD); m.box(8, 9, 7, 2, 1, 1, GOLD)
    m.box(14, 0, 6, 1, 22, 1, WOOD); m.box(14, 22, 6, 1, 3, 1, STEEL)          # spear
    m.box(14, 14, 7, 1, 6, 4, (44, 60, 110)); m.box(14, 16, 8, 1, 2, 2, GOLD)  # banner
    return m


ROSTER_CATS = [(maine_coon, "Maine Coon", "Guerrero"), (esfinge, "Esfinge", "Maga"), (mau, "Mau egipcio", "Arquero"),
               (angora, "Angora", "Clérigo"), (gato_negro, "Gato negro", "Ladrón"), (siames, "Siamés", "Monje")]
ROSTER_DOGS = [(mastin, "Mastín tibetano", "Tanque"), (golden, "Golden retriever", "Chamán"), (labrador, "Labrador", "Lanzahuesos"),
               (beagle, "Beagle", "Rastreador"), (rottweiler, "Rottweiler", "Berserker"), (pastor, "Pastor alemán", "Guardián")]

if __name__ == "__main__":
    W, H = 1920, 1080
    sheet = Image.new("RGB", (W, H)); d = ImageDraw.Draw(sheet)
    for y in range(H):
        if y < H // 2:
            c = (int(40 + y * 0.04), int(70 + y * 0.06), int(150 + y * 0.05))
        else:
            c = (int(150 + (y - H / 2) * 0.03), int(50 + (y - H / 2) * 0.02), int(56 + (y - H / 2) * 0.02))
        d.line([(0, y), (W, y)], fill=c)
    FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"; FR = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
    f_t, f_n, f_c = ImageFont.truetype(FB, 44), ImageFont.truetype(FB, 26), ImageFont.truetype(FR, 22)
    for row, (roster, title, ty) in enumerate([(ROSTER_CATS, "GATOS", 0), (ROSTER_DOGS, "PERROS", H // 2)]):
        d.text((40, ty + 22), title, font=f_t, fill=(255, 255, 255), stroke_width=4, stroke_fill=(20, 14, 30))
        for i, (fn, breed, cls) in enumerate(roster):
            img = render(fn(), seed=i + row * 10)
            sc = min(1.0, 300 / img.width, 400 / img.height)
            if sc < 1: img = img.resize((int(img.width * sc), int(img.height * sc)), Image.LANCZOS)
            cx = 160 + i * 320
            # glow
            gl = Image.new("RGBA", (W, H), (0, 0, 0, 0)); gd = ImageDraw.Draw(gl)
            gd.ellipse((cx - 140, ty + 120, cx + 140, ty + 440), fill=(255, 255, 255, 40))
            sheet.paste(gl.filter(ImageFilter.GaussianBlur(40)), (0, 0), gl.filter(ImageFilter.GaussianBlur(40)))
            sheet.paste(img, (int(cx - img.width / 2), int(ty + 450 - img.height)), img)
            d = ImageDraw.Draw(sheet)
            d.text((cx, ty + 470), breed, font=f_n, fill=(255, 255, 255), anchor="mm", stroke_width=3, stroke_fill=(20, 14, 30))
            d.text((cx, ty + 502), cls, font=f_c, fill=(255, 236, 170), anchor="mm", stroke_width=2, stroke_fill=(20, 14, 30))
    sheet.save("/home/claude/Razas estilo bloques.png")
    print("ok")
