from dataclasses import dataclass


@dataclass(frozen=True)
class Species:
    id: str
    name: str
    scientific: str
    group: str
    shape: str
    length: float
    color: str
    accent: str
    features: tuple = ()


def dinosaur(id, name, scientific, shape, length, color, accent, *features):
    return Species(id, name, scientific, "dinosaur", shape, length, color, accent, features)


def marine(id, name, scientific, shape, length, color, accent, *features):
    return Species(id, name, scientific, "marine", shape, length, color, accent, features)


SPECIES = (
    dinosaur("microraptor", "小盗龙", "Microraptor", "raptor", 0.85, "263b54", "25899c", "four_wings", "feathers"),
    dinosaur("anchiornis", "近鸟龙", "Anchiornis", "raptor", 0.42, "333633", "ba4d42", "four_wings", "feathers", "white_wings", "head_plume"),
    dinosaur("compsognathus", "美颌龙", "Compsognathus", "raptor", 0.95, "756944", "aa8653", "slender", "neck_stripes"),
    dinosaur("allosaurus", "异特龙", "Allosaurus", "theropod", 8.0, "7a7254", "ca7950", "brow_crests", "neck_stripes"),
    dinosaur("velociraptor", "伶盗龙", "Velociraptor", "raptor", 1.9, "773d34", "d79455", "feathers", "neck_stripes", "sickle"),
    dinosaur("deinonychus", "恐爪龙", "Deinonychus", "raptor", 3.2, "736f56", "cfb982", "stocky", "feathers", "sickle"),
    dinosaur("oviraptor", "窃蛋龙", "Oviraptor", "birdlike", 1.7, "775446", "d48a4d", "crest", "feathers", "deep_beak"),
    dinosaur("ornithomimus", "似鸵龙", "Ornithomimus", "birdlike", 3.7, "514b39", "daa86a", "long_legs", "feathers", "white_wings"),
    dinosaur("therizinosaurus", "镰刀龙", "Therizinosaurus", "birdlike", 8.6, "635a47", "c68d57", "tall_neck", "long_claws", "stocky", "feathers"),
    dinosaur("tyrannosaurus", "霸王龙", "Tyrannosaurus", "theropod", 12.3, "675546", "bd7e4f", "massive_head", "short_arms", "mottled"),
    dinosaur("carnotaurus", "牛龙", "Carnotaurus", "theropod", 8.1, "784839", "c16549", "brow_horns", "short_arms", "mottled"),
    dinosaur("spinosaurus", "棘龙", "Spinosaurus", "theropod", 13.5, "4e685c", "ba663a", "long_snout", "sail", "heavy_tail", "neck_stripes"),
    dinosaur("baryonyx", "重爪龙", "Baryonyx", "theropod", 8.3, "5b6246", "ae7d4a", "long_snout", "long_claws", "flecked"),
    dinosaur("dilophosaurus", "双脊龙", "Dilophosaurus", "theropod", 6.5, "698060", "c36349", "slender", "double_crest", "neck_stripes"),
    dinosaur("triceratops", "三角龙", "Triceratops", "ceratopsian", 8.6, "676b4c", "c8975b", "long_horns", "round_frill", "mottled"),
    dinosaur("styracosaurus", "戟龙", "Styracosaurus", "ceratopsian", 5.5, "5b675e", "c67a4b", "crown_frill", "nasal_horn", "neck_stripes"),
    dinosaur("protoceratops", "原角龙", "Protoceratops", "ceratopsian", 1.8, "977647", "dca26f", "round_frill", "stocky", "flecked"),
    dinosaur("psittacosaurus", "鹦鹉嘴龙", "Psittacosaurus", "ceratopsian", 1.7, "655843", "c77a58", "small_frill", "tail_quills", "deep_beak"),
    dinosaur("stegosaurus", "剑龙", "Stegosaurus", "low_quadruped", 8.0, "636f55", "b86d53", "plates", "tail_spikes", "neck_stripes"),
    dinosaur("ankylosaurus", "甲龙", "Ankylosaurus", "low_quadruped", 7.0, "68655e", "a3906b", "armor", "tail_club", "stocky"),
    dinosaur("parasaurolophus", "副栉龙", "Parasaurolophus", "hadrosaur", 8.8, "555f54", "c28b4f", "tubular_crest", "neck_stripes"),
    dinosaur("edmontosaurus", "埃德蒙顿龙", "Edmontosaurus", "hadrosaur", 11.2, "77735e", "bb955f", "duck_bill", "flecked"),
    dinosaur("diplodocus", "梁龙", "Diplodocus", "sauropod", 24.0, "66654c", "b38b57", "low_neck", "whip_tail", "neck_stripes"),
    dinosaur("brachiosaurus", "腕龙", "Brachiosaurus", "sauropod", 21.0, "736d52", "ae9067", "tall_neck", "front_tall", "mottled"),
    dinosaur("saltasaurus", "萨尔塔龙", "Saltasaurus", "sauropod", 10.2, "6c6251", "a18261", "short_neck", "armor", "flecked"),
    marine("bottlenose_dolphin", "宽吻海豚", "Tursiops truncatus", "cetacean", 3.0, "516a7e", "95b7b9", "bottlenose", "dorsal", "countershade"),
    marine("risso_dolphin", "灰海豚", "Grampus griseus", "cetacean", 3.6, "6e7b88", "abbfc1", "melon", "dorsal", "scars"),
    marine("humpback_whale", "座头鲸", "Megaptera novaeangliae", "cetacean", 14.3, "2e4655", "93aeb0", "tubercles", "long_flippers", "countershade", "pleats"),
    marine("gray_whale", "灰鲸", "Eschrichtius robustus", "cetacean", 13.5, "6a7372", "acb3a0", "dorsal_knuckles", "mottled", "barnacles"),
    marine("sperm_whale", "抹香鲸", "Physeter macrocephalus", "cetacean", 15.3, "495668", "869292", "block_head", "pleats", "scars"),
    marine("sea_lion", "海狮", "Zalophus californianus", "pinniped", 2.2, "655446", "95785e", "eared", "long_flippers"),
    marine("sea_otter", "海獭", "Enhydra lutris", "pinniped", 1.3, "5e4937", "bea27c", "rounded_ears", "fur", "paws"),
    marine("duck", "鸭", "Anas platyrhynchos domesticus", "bird", 0.58, "5b7565", "aa8a57", "duck_bill"),
    marine("pelican", "鹈鹕", "Pelecanus onocrotalus", "bird", 1.55, "a99783", "d6a665", "pouch", "white_wings"),
    marine("puffer", "河豚", "Takifugu rubripes", "fish", 0.55, "868059", "c1aa6f", "inflated", "flecked"),
    marine("small_shark", "小型鲨鱼", "Scyliorhinus canicula", "fish", 0.83, "695d53", "c3a482", "shark", "flecked", "countershade"),
    marine("electric_eel", "电鳗", "Electrophorus electricus", "fish", 1.7, "645250", "ac795e", "eel", "countershade"),
    marine("mantis_shrimp", "皮皮虾", "Odontodactylus scyllarus", "shell", 0.17, "357d69", "ce7148", "shrimp"),
    marine("sea_urchin", "海胆", "Strongylocentrotus purpuratus", "shell", 0.14, "665076", "ba8b91", "urchin"),
    marine("conch", "海螺", "Aliger gigas", "shell", 0.24, "be9274", "e0b398", "conch"),
    Species("mosasaurus", "沧龙", "Mosasaurus", "marine_reptile", "marine_reptile", 12.6, "4a6465", "7b9c8d", ("long_snout", "big_flippers", "shark", "neck_stripes")),
    Species("plesiosaurus", "蛇颈龙", "Plesiosaurus", "marine_reptile", "marine_reptile", 3.5, "566d69", "a69065", ("long_neck", "big_flippers", "flecked")),
    Species("ichthyosaurus", "鱼龙", "Ichthyosaurus", "marine_reptile", "marine_reptile", 2.4, "4d6a7b", "9caf9b", ("long_snout", "dorsal", "shark", "countershade")),
    Species("pteranodon", "无齿翼龙", "Pteranodon", "pterosaur", "pterosaur", 2.0, "544b42", "b98463", ("long_crest", "short_tail")),
    Species("quetzalcoatlus", "风神翼龙", "Quetzalcoatlus", "pterosaur", "pterosaur", 3.8, "6c5d4d", "cc9869", ("tall_neck", "pointed_crest", "short_tail")),
)
