from math import cos, pi, sin


def profile(points):
    return [(x, 0, height, width, depth) for x, height, width, depth in points]


def tapered_fin(sculpt, name, sweep, reverse=False):
    # Distributed elliptical sections preserve a rounded leading edge and a fine tip.
    return sculpt.tube(name, sweep[::-1] if reverse else sweep, rings=35, sides=24, texture=False)


def cetacean_eye(sculpt, x, y, z, radius):
    for side in (-1, 1):
        sculpt.oval("EyeSocket", (x, side * y, z), (radius*1.8, radius*.68, radius*1.05))
        sculpt.oval("Eye", (x+.013, side*(y+radius*.38), z), (radius*.58, radius*.33, radius*.52), sculpt.pupil)


def dorsal_dolphin(sculpt):
    sculpt.core(profile([
        (-2.37,.67,.008,.009),(-2.10,.675,.142,.064),(-1.84,.70,.137,.125),
        (-1.45,.74,.205,.193),(-1.03,.77,.314,.276),(-.57,.79,.402,.334),
        (-.06,.79,.431,.360),(.47,.79,.405,.358),(.90,.80,.355,.340),
        (1.24,.805,.304,.30),(1.42,.781,.254,.233),(1.56,.735,.218,.152),
        (1.67,.703,.172,.091),(1.86,.698,.135,.061),(2.04,.695,.089,.043),(2.13,.693,.012,.018),
    ]))
    cetacean_eye(sculpt, 1.36, .272, .797, .034)
    for side in (-1, 1):
        sculpt.tube("JawSeam", [(1.16,side*.300,.700,.003,.005),(1.41,side*.249,.648,.004,.005),
                                (1.65,side*.176,.650,.004,.005),(1.91,side*.122,.660,.004,.005),
                                (2.08,side*.062,.669,.003,.004)], sculpt.mouth, rings=30, sides=8, texture=False)
        sculpt.blade("SweptPectoral",(.38,side*.40,.62),[(.62,side*.37,.62),(.32,side*.63,.52),
                     (-.40,side*.92,.34),(-.45,side*.70,.42),(-.08,side*.52,.47),(.15,side*.36,.43)],
                     sculpt.belly,resolution=17)
        sculpt.blade("TailFluke",(-2.16,0,.685),[(-2.00,0,.70),(-2.04,side*.25,.716),
                     (-2.31,side*.56,.76),(-2.51,side*.79,.79),(-2.40,side*.43,.67),
                     (-2.31,side*.21,.65),(-2.36,0,.665)], sculpt.feather,resolution=18)
    sculpt.blade("SweptDorsal",(-.31,0,1.117),[(.24,0,1.129),(-.064,0,1.398),(-.40,0,1.658),
                 (-.55,0,1.689),(-.49,0,1.514),(-.56,0,1.328),(-.81,0,1.058)],
                 sculpt.feather,resolution=20)
    sculpt.oval("Blowhole", (1.06,0,1.136), (.083,.037,.015), sculpt.mouth)
    return (1.04,0,1.15),(-.87,0,1.10),(-.06,.44,.79),(-2.12,0,.72)


def humpback(sculpt):
    sculpt.core(profile([
        (-2.35,.79,.012,.020),(-2.06,.77,.136,.091),(-1.74,.76,.182,.155),
        (-1.41,.75,.254,.245),(-1.00,.74,.391,.354),(-.54,.73,.515,.428),
        (-.10,.74,.572,.468),(.35,.76,.589,.486),(.73,.78,.561,.471),
        (1.07,.80,.529,.410),(1.42,.82,.442,.320),(1.73,.85,.347,.253),
        (2.00,.865,.256,.186),(2.17,.875,.138,.112),(2.26,.875,.016,.022),
    ]))
    cetacean_eye(sculpt, 1.29, .470, .738, .043)
    for side in (-1,1):
        sculpt.tube("MouthLine", [(1.02,side*.493,.676,.006,.008),(1.40,side*.42,.688,.006,.009),
                    (1.75,side*.32,.723,.006,.009),(2.04,side*.22,.768,.005,.007),
                    (2.21,side*.095,.804,.003,.004)], sculpt.mouth, rings=34,sides=8,texture=False)
        sculpt.blade("LongScallopedPectoral",(.57,side*.49,.58),[(.94,side*.45,.59),(.72,side*.69,.56),
                     (.58,side*.85,.53),(.59,side*.93,.50),(.45,side*1.07,.46),(.42,side*1.19,.42),
                     (.29,side*1.31,.38),(.27,side*1.47,.33),(.02,side*1.73,.27),
                     (-.34,side*2.00,.19),(-.52,side*2.05,.15),(-.48,side*1.82,.20),
                     (-.24,side*1.44,.31),(.02,side*.93,.41),(.23,side*.51,.46)], sculpt.belly,resolution=18)
        sculpt.blade("Fluke",(-2.14,0,.78),[(-1.98,0,.77),(-2.02,side*.38,.80),(-2.16,side*.77,.85),
                     (-2.62,side*1.03,.89),(-2.52,side*.84,.81),(-2.65,side*.55,.74),
                     (-2.55,side*.29,.71),(-2.45,0,.77)], sculpt.belly,resolution=20)
        for i in range(8):
            spread = .024 + i*.047
            sculpt.tube("ThroatGroove", [(2.05,side*spread*.48,.732,.003,.004),(1.72,side*spread*.69,.617+i*.008,.004,.006),
                       (1.25,side*spread*.94,.475+i*.012,.004,.006),(.71,side*spread,.338+i*.015,.004,.006),
                       (.18,side*spread*.93,.271+i*.009,.003,.004)], sculpt.belly, rings=28, sides=8, texture=False)
        for i, x in enumerate([1.43,1.58,1.73,1.87,2.00,2.11]):
            sculpt.oval("RostrumTubercle", (x,side*(.27-.026*i),1.042-.024*i), (.038,.032,.032),sculpt.belly)
    sculpt.blade("SmallDorsal",(-1.18,0,1.07),[(-.82,0,1.115),(-1.03,0,1.316),
                 (-1.23,0,1.273),(-1.25,0,1.15),(-1.50,0,.97)],sculpt.feather,resolution=12)
    return (1.04,0,1.22),(-.25,0,1.22),(.25,.61,.76),(-2.07,0,.83)


def tyrannosaurus(sculpt):
    hip = 1.47
    sculpt.core(profile([
        (-3.05,1.55,.006,.007),(-2.63,1.518,.102,.102),(-2.01,1.47,.183,.172),
        (-1.39,1.45,.306,.290),(-.82,1.43,.431,.439),(-.34,1.45,.499,.520),
        (.14,1.49,.518,.535),(.51,1.56,.420,.430),(.77,1.75,.332,.327),
        (.86,1.96,.348,.354),(1.08,2.125,.421,.402),(1.45,2.177,.442,.409),
        (1.83,2.156,.367,.322),(2.16,2.105,.286,.260),(2.37,2.064,.237,.213),(2.47,2.051,.045,.064),
    ]))
    sculpt.tube("LowerJaw", profile([(.99,1.88,.155,.101),(1.24,1.843,.307,.224),
                (1.64,1.827,.318,.178),(2.01,1.809,.245,.147),(2.34,1.84,.208,.118),(2.44,1.866,.055,.046)]), rings=65, sides=46)
    for side in (-1,1):
        y = side
        sculpt.oval("TemporalMuscle",(1.21,y*.304,2.103),(.285,.146,.247))
        sculpt.tube("UpperLip",[(1.32,y*.365,1.887,.014,.022),(1.63,y*.344,1.877,.016,.019),
                    (2.04,y*.288,1.868,.012,.015),(2.36,y*.184,1.894,.011,.011)],sculpt.mouth,rings=26,sides=9)
        sculpt.oval("BrowRidge",(1.56,y*.391,2.276),(.209,.113,.115))
        sculpt.oval("Iris",(1.63,y*.468,2.185),(.055,.027,.044),sculpt.eye)
        sculpt.oval("Pupil",(1.64,y*.484,2.185),(.025,.013,.031),sculpt.pupil)
        sculpt.oval("Nostril",(2.22,y*.241,2.158),(.070,.026,.026),sculpt.mouth)
        for i in range(8):
            x = 1.48+i*.105
            jaw_width = (.37 - i*.019)*y
            root_height = 1.901 - i*.001
            sculpt.horn_curve("ExposedTooth",(x,jaw_width,root_height),(x-.012,jaw_width*.98,root_height-.075+abs(i-3)*.007),.024,bend=-.012)
        shift = y*.135
        sculpt.limb("LoadBearingHindLeg", (-.31,y*.383,hip+.065),(.06+shift,y*.493,.792),(-.25+shift,y*.525,.095),.333,talon=.084)
        sculpt.oval("ThighMuscle",(-.36+shift,y*.44,1.169),(.31,.194,.405))
        sculpt.limb("ShortForelimb",(.60,y*.307,1.484),(.68,y*.391,1.179),(.86,y*.373,1.233),.106,fingers=2,talon=.067)
    return (1.55,0,2.55),(-.47,0,1.985),(-.34,.52,1.43),(-2.73,0,1.58)


def triceratops(sculpt):
    sculpt.core(profile([
        (-2.37,.68,.009,.012),(-1.94,.75,.139,.116),(-1.52,.82,.237,.197),
        (-1.12,.91,.339,.314),(-.78,1.035,.572,.529),(-.33,1.105,.687,.613),
        (.16,1.115,.710,.631),(.61,1.13,.652,.573),(.95,1.115,.484,.467),
        (1.23,1.085,.394,.380),(1.48,1.015,.393,.365),(1.72,.91,.359,.322),
        (1.98,.815,.285,.225),(2.21,.745,.180,.188),(2.35,.714,.101,.113),(2.44,.690,.019,.042),
    ]))
    frill_edge = [(1.07+.14*abs(cos(a)),.75*cos(a),1.315+.62*sin(a)) for a in [index*2*pi/28 for index in range(28)]]
    sculpt.blade("FlaredParietalFrill",(1.32,0,1.23),frill_edge,sculpt.feather,resolution=18)
    sculpt.blade("FrillCenter",(1.33,0,1.26),[(x+.047,y*.77,1.30+(z-1.30)*.77) for x,y,z in frill_edge],sculpt.belly,resolution=16)
    sculpt.tube("HeavyLowerBeak",profile([(1.63,.768,.239,.160),(1.95,.681,.235,.137),
                (2.19,.641,.179,.096),(2.38,.622,.102,.070),(2.45,.643,.024,.023)]),sculpt.horn,rings=32,sides=30)
    sculpt.tube("UpperBeak",profile([(2.21,.714,.141,.088),(2.37,.686,.100,.077),(2.46,.634,.012,.028)]),sculpt.horn)
    for side in (-1,1):
        for index in range(10):
            angle = .18 + index*.29
            x = 1.07+.14*abs(cos(angle))
            sculpt.oval("FrillRimScute",(x,side*.75*cos(angle),1.315+.62*sin(angle)),(.081,.055,.065),sculpt.feather)
        sculpt.horn_curve("BrowHorn",(1.67,side*.26,1.212),(2.26,side*.43,1.752),.155,bend=.04)
        sculpt.oval("EyeSocket",(1.748,side*.324,1.115),(.107,.051,.07))
        sculpt.oval("Iris",(1.779,side*.365,1.107),(.043,.022,.032),sculpt.eye)
        sculpt.oval("Pupil",(1.791,side*.382,1.107),(.022,.012,.025),sculpt.pupil)
        sculpt.limb("RearPillar",(-.62,side*.468,1.047),(-.74+side*.10,side*.493,.557),(-.70+side*.08,side*.535,.085),.279,talon=.035)
        sculpt.limb("AngledForeleg",(.64,side*.454,1.061),(.82-side*.08,side*.575,.554),(.75-side*.09,side*.583,.082),.287,talon=.036)
        sculpt.oval("ShoulderShield",(.56,side*.478,1.072),(.321,.191,.358))
    sculpt.horn_curve("NasalHorn",(2.14,0,.888),(2.39,0,1.153),.107,bend=.021)
    return (1.51,0,1.38),(-.20,0,1.74),(.08,.71,1.10),(-2.05,0,.75)


CUSTOM_ANATOMY = {
    "bottlenose_dolphin": dorsal_dolphin,
    "humpback_whale": humpback,
    "tyrannosaurus": tyrannosaurus,
    "triceratops": triceratops,
}
