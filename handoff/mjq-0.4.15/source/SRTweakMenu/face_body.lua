-- Use the stock character editor's live customization record without opening its UI.
local G = require("game")
local B = {}
local restore
local preview_skin
-- Native pcr callback CRCs resolve through the stock character-editor text.
-- SR2 uses raw lowercase CRC32 and big-endian CRC fields in .le_strings.
local LABELS = {
  [0x017C4F45] = "Lower Lid Slant",
  [0x01B26ADD] = "Ronin Compliment 2",
  [0x02587581] = "Age",
  [0x02AD2034] = "Bridge Width",
  [0x056C1F16] = "Upper Lip Shape",
  [0x0599A091] = "Jaw Depth",
  [0x07F1C29F] = "Ear Bend",
  [0x080CDC50] = "Thug Style 12",
  [0x08449CA3] = "Suffering",
  [0x09AC99FA] = "Average",
  [0x0B54E099] = "Brow Curve",
  [0x0BBF8C0D] = "Forehead Depth",
  [0x0CCAE6D3] = "Skull Top Height",
  [0x0F611849] = "Thug Style 8",
  [0x0F7165C2] = "Septum Width",
  [0x104689B4] = "Chin Depth",
  [0x10D5032B] = "Samedi Taunt 1",
  [0x11149FB1] = "Eye Separation",
  [0x118B89F5] = "Crazy Style",
  [0x12A6D5E0] = "Angry ",
  [0x13817B23] = "Logo Color",
  [0x1406FC79] = "Face Width",
  [0x14598A4D] = "Quizzical",
  [0x148A3947] = "Old",
  [0x14927DD5] = "Blowin Kisses",
  [0x15E161FF] = "Eye Set",
  [0x1675D0F4] = "Body",
  [0x1685C154] = "Forehead",
  [0x170CDA71] = "Brotherhood Taunt 1",
  [0x173DE596] = "Ear Length",
  [0x17EFCF87] = "Ear Height",
  [0x183DC5DE] = "Thug Style 4",
  [0x1891A09E] = "Cheekbone Spacing",
  [0x193700FB] = "Secondary Color",
  [0x19F29559] = "Ear Width",
  [0x1A49F5E7] = "Salute",
  [0x1BCD9286] = "Upper Lip Width",
  [0x1C0E1D86] = "Jaw Height",
  [0x1C30DD7C] = "Fat",
  [0x1D2431FE] = "Happy Days",
  [0x1D99EE92] = "Nose Roll",
  [0x1F245503] = "Male",
  [0x20616B1B] = "Death 1",
  [0x20BC02D1] = "Na-na-na-nana-na",
  [0x227B315D] = "Skull Back Depth",
  [0x239EE211] = "Eye Color",
  [0x24A376BE] = "Tip Width",
  [0x24E50CDD] = "Brow Arch",
  [0x25EC1D4B] = "Ear Pitch",
  [0x262C4340] = "Nose",
  [0x27BD9495] = "Ear Yaw",
  [0x27D1C6C8] = "YEAH!",
  [0x283CC205] = "Mouth Sides",
  [0x2864F319] = "Young",
  [0x288C198E] = "Face Scaling",
  [0x28A498C3] = "Default Male",
  [0x290A4EFA] = "The Dumper",
  [0x2947EA93] = "Upper Lip Edges Size",
  [0x29784E2F] = "Nose Length",
  [0x299F1493] = "Nostril Width",
  [0x29AA643E] = "Nose Height",
  [0x2A8BEE82] = "Cheek Height",
  [0x2AB28D84] = "Double Chin Depth",
  [0x2B3ABEC2] = "Middle Brow Height",
  [0x2B3BAB44] = "You will lose all the changes you have made.\nThis action cannot be reverted.\n\nContinue?",
  [0x2C6CBC1B] = "Brow Depth",
  [0x2C809DD0] = "Temple Depth",
  [0x2C86BAE4] = "Eyelid Look",
  [0x2D81F956] = "Muscularity",
  [0x2DB7FFAA] = "Bridge Height",
  [0x2E678AE3] = "Neck Slice",
  [0x3036602E] = "Nose Yaw",
  [0x319B3D5C] = "Skull Back Length",
  [0x31CEE5F4] = "Cheekbone Width",
  [0x326D695B] = "Nostril Size",
  [0x32AAA1E5] = "Lady Sway",
  [0x32E39BDD] = "Mouth",
  [0x33D09A87] = "Oh No You Di-in't",
  [0x33DC38D2] = "Fatness",
  [0x348DC3D4] = "Head Hair Primary Color",
  [0x349F00F2] = "Ronin Taunt 4",
  [0x35D36C7B] = "Face Global",
  [0x362548A3] = "Brotherhood Compliment 1",
  [0x3773C795] = "Race Presets",
  [0x38758276] = "Cheek Crease",
  [0x38918420] = "Cheek Spacing",
  [0x3A64103D] = "Cheekbones",
  [0x3AF7E73E] = "Outer Brow Height",
  [0x3B0B00FE] = "Upper Lip Edges Length",
  [0x3B2922D2] = "Skull Top Height",
  [0x3C8846C2] = "Sad",
  [0x3CCD908E] = "Samedi Compliment 3",
  [0x3D9E1C75] = "Cheekbone Elevation",
  [0x3EB2970B] = "Make-up",
  [0x3EF1A0D0] = "Eye Size",
  [0x40B3D408] = "Facial Expression",
  [0x40BB16AF] = "Lower Eyelid Curve",
  [0x40BC691F] = "Athletic",
  [0x413D0F62] = "Ear Roll",
  [0x419BF37B] = "Style",
  [0x41BE6661] = "Personality",
  [0x41C3F763] = "Mouth Corners",
  [0x4254E8EC] = "Cheekbone Height",
  [0x42C0556A] = "Lady Thug",
  [0x44072AE9] = "Luminosity",
  [0x4408A27D] = "Facial Expression",
  [0x44C64B62] = "LOGO COLOR",
  [0x44D7AA11] = "The Wanker",
  [0x44F5F47D] = "Ronin Taunt 1",
  [0x45AD9173] = "Lady Swing",
  [0x45EFBDBB] = "Upper Lip Side Size",
  [0x464FBC2C] = "Brotherhood Compliment 4",
  [0x469FC4D0] = "Bottom Lip Middle Size",
  [0x46C5628B] = "Build Presets",
  [0x46D4E0EB] = "Lower Lip Side Height",
  [0x480977B0] = "Inner Brow Height",
  [0x482C88F4] = "Mouth",
  [0x485A802E] = "Middle Aged",
  [0x4A516F2F] = "Cheek Width",
  [0x4A960A72] = "Bodybuilder",
  [0x4BCAA018] = "Samedi Compliment 2",
  [0x4C4BBE19] = "Nostril Height",
  [0x4C999408] = "Nostril Length",
  [0x4CCA0CC4] = "Sex",
  [0x4EDF4A50] = "Default Female 2",
  [0x4F8AC5EB] = "Chin And Jaw",
  [0x4FBD95C9] = "Forehead",
  [0x508AAF75] = "Nostril Middle Height",
  [0x50D6F65E] = "Smack that Ass",
  [0x51533DB7] = "Ear Bottom",
  [0x520FBC14] = "Ear Lobe",
  [0x52A1A6AD] = "Hue",
  [0x52B1FAF0] = "Jaw Spacing",
  [0x53240F91] = "African American",
  [0x53D075F6] = "Female 1",
  [0x53DCD205] = "Lobe Height",
  [0x54546AFB] = "Choosing a Preset reverts all other changes you've made and you will lose all previous changes.\n\nContinue?",
  [0x56514B94] = "Remove All Clothing",
  [0x5680DBDF] = "Skin Color",
  [0x57BB3247] = "Roar",
  [0x58602CAD] = "Nostril Middle Width",
  [0x58F8F3A7] = "Ear Spacing",
  [0x5960BA75] = "Chest Bump",
  [0x59883DB6] = "Eyeball Spacing",
  [0x5A0B8204] = "Forehead Height",
  [0x5B33F173] = "Mouth Depth",
  [0x5B996782] = "Mouth Side Height",
  [0x5BD7AB58] = "Eyeball Size",
  [0x5D2A12B3] = "Eye Depth",
  [0x5D93576D] = "Ear Depth",
  [0x5E0D7E6C] = "Dog Piss",
  [0x5EE475E8] = "Start Game",
  [0x5F984BE5] = "Sex Presets",
  [0x603B7A5E] = "Chin",
  [0x609C2BBA] = "Facial Hair Color",
  [0x60BFF7A4] = "Samedi Taunt 4",
  [0x60C50B0E] = "Wear Style",
  [0x617EA50C] = "Age Presets",
  [0x61E17D7A] = "Thug Style 1",
  [0x63954D43] = "I'm Number 1",
  [0x661D4EA6] = "Voice",
  [0x6678DEB0] = "Slope Depth",
  [0x668CB963] = "Bouncin Style",
  [0x67662EFE] = "Brotherhood Taunt 4",
  [0x681E08B5] = "Lower Lip Middle Height",
  [0x68826275] = "Nostril Thickness",
  [0x6976D9BE] = "Exit Player Creation?",
  [0x6A230168] = "The Jig",
  [0x6A722734] = "Primary Color",
  [0x6BD6A33B] = "Disgusted",
  [0x6C8A70B0] = "Happy ",
  [0x6CCEA965] = "Cheekbone Height",
  [0x6D1F2EDF] = "Neck Back Depth",
  [0x6D4EC571] = "Ha Ha!",
  [0x6DAED245] = "Upper Lip Notch",
  [0x6F3AF548] = "Thug Style 5",
  [0x6FA316F4] = "Presets",
  [0x70240A6B] = "Chin Bulge",
  [0x71082EEA] = "Male 1",
  [0x71389F82] = "Obese",
  [0x71AA0D5F] = "Eyelid Shape",
  [0x74CF9E4D] = "Chin",
  [0x74D220E9] = "Muscularity",
  [0x74F931D3] = "Upper Lip Middle Length",
  [0x75A19B28] = "Ear Roll",
  [0x764F358A] = "Nose Depth",
  [0x76848911] = "Eye Height",
  [0x76B55A4B] = "Ronin Compliment 3",
  [0x77FF6728] = "Lip Notch",
  [0x7847B626] = "Pain",
  [0x786628DF] = "Gangsta Lean",
  [0x79169832] = "Eyelid Fold",
  [0x7A2352FA] = "Mouth Bite",
  [0x7AB774F0] = "Eye Elevation",
  [0x7B6FDA2B] = "Crown",
  [0x7BE56B39] = "Lower Lip Middle Size",
  [0x7C10F6F2] = "Jowl Height",
  [0x7D4CD31E] = "Mouth Edges",
  [0x7DD245DE] = "Emaciated",
  [0x7E100C96] = "Dopey ",
  [0x7E1FE1A6] = "Cheek Fatness",
  [0x7EA0F51C] = "Nose Elevation",
  [0x7EBF7536] = "Lower Lip Side Size",
  [0x7F0BECC6] = "Thug Style 11",
  [0x7F43AC35] = "Anguish",
  [0x80B1B94E] = "Ears",
  [0x82031714] = "Tip Spacing",
  [0x83F68E65] = "Chin Crease",
  [0x842D6044] = "Take a Bow",
  [0x85D90B20] = "Nose Tip",
  [0x86906987] = "Crown",
  [0x87DCFF8B] = "Brow Spacing",
  [0x88191DD6] = "Upper Lid Length",
  [0x8882D84F] = "Thug Style 3",
  [0x896F075D] = "Mouth Width",
  [0x89D1B871] = "Fearful",
  [0x89DC5291] = "Samedi Taunt 2",
  [0x8B349C5D] = "Overweight",
  [0x8BBADCFC] = "Smarmy ",
  [0x8BEC5384] = "Tip Elevation",
  [0x8CC22B40] = "Build",
  [0x8D9B2C6F] = "Ehhhhhhh!",
  [0x8DE0D9A2] = "Cheekbone Size",
  [0x8E058BCB] = "Brotherhood Taunt 2",
  [0x8FA409E3] = "Asian",
  [0x8FCFA143] = "Ear Width",
  [0x8FEF1C56] = "Thug Style 2",
  [0x902864F8] = "Ear Elevation",
  [0x90B5E298] = "Head Hair Secondary Color",
  [0x90BC7FFD] = "Skull Top Width",
  [0x91058DEA] = "Thug Style 9",
  [0x919A4DE6] = "Nostril Height",
  [0x91A77F95] = "Mouth Size",
  [0x91C66C66] = "Bashful",
  [0x9252FF9B] = "Ear Tip",
  [0x966849F3] = "Thug Style 6",
  [0x96FDAFA8] = "Double Chin Height",
  [0x9707CF10] = "Eyes",
  [0x976375EA] = "Double Chin",
  [0x97CE8ACD] = "Mouth Shape",
  [0x980D4BB6] = "Nose Pitch",
  [0x989A027A] = "Female 2",
  [0x98BB3B67] = "Ronin Compliment 1",
  [0x98E772ED] = "Taunt",
  [0x99097D81] = "African",
  [0x99539872] = "Sneering",
  [0x9B0FF8D6] = "Female 1",
  [0x9BD79F34] = "Skull Size",
  [0x9DC1D95B] = "Hair",
  [0x9F55844C] = "Scared",
  [0x9FA53E6B] = "Nostril Elevation",
  [0xA0AF9C59] = "Brow Elevation",
  [0xA19E5DAF] = "Mouth Angle",
  [0xA2A9052D] = "Samedi Compliment 4",
  [0xA2DED2A5] = "Neck Back Elevation",
  [0xA3BC7B47] = "Jaw Height",
  [0xA413C3A4] = "Nose Width",
  [0xA43A357C] = "Cheeks",
  [0xA5847B58] = "Eyeball Depth",
  [0xA8DF83F3] = "Mouth Side Size",
  [0xA8F5AE34] = "Upper Lid Slant",
  [0xAA80BE26] = "Asian",
  [0xAAD9CB3D] = "Come Get Some",
  [0xAAFB9551] = "Ronin Taunt 3",
  [0xABA3F05F] = "Lady Bounce",
  [0xABD70F54] = "Septum Height",
  [0xACDB8902] = "Male 3",
  [0xACE5FE67] = "Lower Lip Shape",
  [0xADD8478A] = "Build",
  [0xAEF8E465] = "Brow Height",
  [0xAF2C1919] = "Brotherhood Compliment 2",
  [0xAF3AA728] = "Jowls",
  [0xAF6218A2] = "Face Age",
  [0xAF880E7D] = "Cheekbone Size",
  [0xAFB2D59D] = "Lower Lid Length",
  [0xAFE83654] = "Jaw",
  [0xB0031F40] = "Vomit",
  [0xB02D1C7B] = "Bottom Lip Edges Size",
  [0xB0E19755] = "Nose",
  [0xB0E64F2C] = "Hair",
  [0xB24473F7] = "Lower Lip Width",
  [0xB34AEDF4] = "Mellow ",
  [0xB3D12951] = "Ear Angle",
  [0xB424289E] = "Slope Width",
  [0xB43D3862] = "Saturation",
  [0xB4E7D4A1] = "Joyful",
  [0xB50B0A60] = "Insane",
  [0xB62B110E] = "Saintly",
  [0xB71E5D51] = "Race",
  [0xB76EDB59] = "Middle Finger",
  [0xB80CEC1E] = "Surprised",
  [0xB818AA3B] = "Start Game",
  [0xB8F80D16] = "Female 3",
  [0xB9683AA1] = "Death 2",
  [0xB9B5536B] = "Ride that Donkey",
  [0xB9D7A3CA] = "Male 2",
  [0xBA425966] = "Male 2",
  [0xBAB24E34] = "Nose Shape",
  [0xBBBDA11D] = "Temple Width",
  [0xBC46CE4C] = "Crown Height",
  [0xBC94E45D] = "Crown Length",
  [0xBED89772] = "Flex",
  [0xBF2DA92F] = "Eyeball Height",
  [0xBF43D8F1] = "Neck Back Width",
  [0xBF5C1C15] = "Fat",
  [0xC038255F] = "Lower Eyelid Height",
  [0xC1A96193] = "Compliment",
  [0xC20B259D] = "Ears",
  [0xC2126465] = "Old",
  [0xC21A7F9A] = "Chin Width",
  [0xC4273334] = "Lower Lip Notch",
  [0xC620D4BB] = "Grumpy ",
  [0xC65A0A57] = "Face Depth",
  [0xC689ED48] = "Upper Eyelid Curve",
  [0xC7042FD6] = "You Crazy?",
  [0xC742F7B3] = "Forehead Shape",
  [0xC76E9A85] = "Double Chin",
  [0xC89FB426] = "Logo",
  [0xC93162C8] = "Slope Height",
  [0xC9616BF4] = "Ear Spacing",
  [0xC976736B] = "Tertiary Color",
  [0xC9C6C184] = "Brow",
  [0xC9DFA7E4] = "I Can't Hear You!",
  [0xCA31EE38] = "Tip Size",
  [0xCA619F99] = "Default Female",
  [0xCAA76569] = "Temple Height",
  [0xCB4651BE] = "Burly",
  [0xCBAE6377] = "Ear Depth",
  [0xCC8DA34F] = "Movement Style",
  [0xCD0BBA9D] = "Jaw",
  [0xCD5D88DA] = "Ear Longitude",
  [0xCE4EB481] = "Double Chin Height",
  [0xCE80EF75] = "Haughty",
  [0xCEB263FD] = "Spit 'n Flick",
  [0xCEF80173] = "Cheekbones",
  [0xCF2CAD43] = "Eyes",
  [0xD06C36C3] = "Eye Spacing",
  [0xD0F1D61A] = "Bridge Depth",
  [0xD178DF68] = "Face Height",
  [0xD2C3F1A2] = "Samedi Compliment 1",
  [0xD32D6AFE] = "Eyelid Slant",
  [0xD42AF1EE] = "Jowl Depth",
  [0xD4482DF1] = "Tip Height",
  [0xD4F31DB5] = "Lower Lip Size",
  [0xD53DF822] = "Mouth Elevation",
  [0xD5F022FC] = "Ear Openness",
  [0xD6A18B84] = "Inebriated",
  [0xD6C110C7] = "Brow Angle",
  [0xD70302DE] = "Chin Elevation",
  [0xD73B7A14] = "Body",
  [0xD7C556BF] = "Jaw Width",
  [0xD82B298F] = "Brotherhood Compliment 3",
  [0xD9066C1B] = "Iris Size",
  [0xD9B75E99] = "Embarrassed",
  [0xD9D16388] = "Bridge Length",
  [0xD9E37A23] = "Forehead Width",
  [0xDAB33FB2] = "Teabag",
  [0xDB0C19D1] = "Lower Lip Length",
  [0xDC3C925E] = "Caucasian",
  [0xDCA4C0C9] = "Lady Pimp",
  [0xDCBBF20A] = "Chin Shape",
  [0xDDDEFBAB] = "Smooth Criminal",
  [0xDDFCA5C7] = "Ronin Taunt 2",
  [0xDE8CE4F0] = "Face",
  [0xDF00D2C6] = "Face",
  [0xDFBDBBF2] = "Sleepy ",
  [0xE096B76B] = "Cheeks",
  [0xE0C6718F] = "Combat Style",
  [0xE16F7965] = "Thug Style 7",
  [0xE1BC3F59] = "Upper Lip Size",
  [0xE2CB7269] = "Color",
  [0xE39213DA] = "Cheekbone Depth",
  [0xE3BBE1BC] = "Temple Spacing",
  [0xE44EC15A] = "Female",
  [0xE4A6209E] = "Cheek Depth",
  [0xE562C085] = "Body Shape",
  [0xE602BD7C] = "Thug Style 10",
  [0xE67A2F18] = "Jowl Spacing",
  [0xE6DEDE51] = "Eye Folds Height",
  [0xE80577D0] = "Temple Elevation",
  [0xE87F5A38] = "Chin Length",
  [0xE8AD7029] = "Chin Height",
  [0xE8D1CFE8] = "Ronin Compliment 4",
  [0xE8D7C46C] = "Upper Lip Middle Size",
  [0xE8E7C552] = "Evil",
  [0xEA1B0BC9] = "Ear Height",
  [0xEAC921D8] = "Ear Length",
  [0xEB75E759] = "Ear Rim",
  [0xEB9905D1] = "Caucasian",
  [0xEC5593A9] = "Upper Lip Side Height",
  [0xEC963FF5] = "Ear Curve",
  [0xEDE65242] = "Mouth Height",
  [0xEE4C371C] = "Blank",
  [0xEF785A67] = "Nostril Elevation",
  [0xEF8C0B6A] = "Nose Size",
  [0xEFDC9E73] = "Chin Dimple",
  [0xF027C773] = "Skull Back Width",
  [0xF030051F] = "WARNING",
  [0xF03B4E69] = "Ear Inside",
  [0xF066A97A] = "Upper Lip Middle Height",
  [0xF228D4C3] = "WARNING",
  [0xF236220D] = "Eyeball Size",
  [0xF25FE3DA] = "Hispanic",
  [0xF2D40D0A] = "Nose Slope",
  [0xF327CA71] = "Roguish ",
  [0xF32A50D2] = "Woof Woof Woof",
  [0xF3524FB8] = "Nostril Spacing",
  [0xF44794CB] = "Thumbs Up",
  [0xF51022FC] = "Nostril Width",
  [0xF5DCB448] = "Cheekbone Depth",
  [0xF641F869] = "Slender",
  [0xF6FF8090] = "Tip Depth",
  [0xF7C98A98] = "Bridge Curve",
  [0xF7F3336C] = "Crown Width",
  [0xF8A76519] = "Tip Height",
  [0xF8E82CC0] = "Pimp Lean",
  [0xF8EE7BAA] = "Double Chin Width",
  [0xF902BB5D] = "Brotherhood Taunt 3",
  [0xFA9C1CF9] = "A-O-Kay",
  [0xFB0734DB] = "Brow",
  [0xFB42E6E3] = "Lobe Size",
  [0xFBC3E2BD] = "Nostril Depth",
  [0xFBF887DD] = "Face Fatness",
  [0xFC0318AA] = "Variations",
  [0xFC62C226] = "Muscularity",
  [0xFCA7D19A] = "Upper Lip Length",
  [0xFD119D96] = "Wear Options",
  [0xFE04F788] = "Chin Pitch",
  [0xFE304A35] = "Brow Width",
  [0xFEA9523D] = "Forehead Height",
  [0xFED0607F] = "Upper Eyelid Height",
  [0xFEDB6207] = "Samedi Taunt 3",
  [0xFF6AE080] = "Ear Elevation",
  [0xFF72B2AF] = "Face Global",
  [0xFF85E8D9] = "Default Male 2",
  [0xFFDB4DE2] = "Mouth Side Depth",
}
local NAME_LABELS = {
  ["asian"] = "Asian",
  ["ball depth"] = "Tip Depth",
  ["ball elevation"] = "Tip Elevation",
  ["ball height"] = "Tip Height",
  ["ball width"] = "Tip Width",
  ["body fat"] = "Fatness",
  ["body muscle"] = "Muscularity",
  ["bridge depth"] = "Bridge Depth",
  ["bridge elevation"] = "Bridge Height",
  ["bridge width"] = "Bridge Width",
  ["brow depth"] = "Brow Depth",
  ["brow spacing"] = "Brow Spacing",
  ["brow width"] = "Brow Width",
  ["cheekbones depth"] = "Cheekbone Depth",
  ["cheekbones elevation"] = "Cheekbone Height",
  ["cheekbones size"] = "Cheekbone Size",
  ["cheekbones spacing"] = "Cheekbone Spacing",
  ["cheeks depth"] = "Cheek Depth",
  ["cheeks elevation"] = "Cheek Height",
  ["cheeks spacing"] = "Cheek Spacing",
  ["chin depth"] = "Chin Depth",
  ["chin dimple"] = "Chin Dimple",
  ["chin elevation"] = "Chin Elevation",
  ["chin height"] = "Chin Height",
  ["chin width"] = "Chin Width",
  ["double chin depth"] = "Double Chin Depth",
  ["double chin elevation"] = "Double Chin Height",
  ["double chin width"] = "Double Chin Width",
  ["ears depth"] = "Ear Depth",
  ["ears elevation"] = "Ear Elevation",
  ["ears height"] = "Ear Height",
  ["ears length"] = "Ear Length",
  ["ears pitch"] = "Ear Angle",
  ["ears roll"] = "Ear Roll",
  ["ears spacing"] = "Ear Spacing",
  ["ears width"] = "Ear Width",
  ["ears yaw"] = "Ear Openness",
  ["eye folds elevation"] = "Eye Folds Height",
  ["eyeballs depth"] = "Eyeball Depth",
  ["eyeballs elevation"] = "Eyeball Height",
  ["eyeballs size"] = "Eyeball Size",
  ["eyeballs spacing"] = "Eyeball Spacing",
  ["face age"] = "Face Age",
  ["forehead depth"] = "Forehead Depth",
  ["forehead elevation"] = "Forehead Height",
  ["forehead width"] = "Forehead Width",
  ["inner brow elevation"] = "Inner Brow Height",
  ["iris size"] = "Iris Size",
  ["jaw depth"] = "Jaw Depth",
  ["jaw elevation"] = "Jaw Height",
  ["jaw spacing"] = "Jaw Spacing",
  ["jowls depth"] = "Jowl Depth",
  ["jowls elevation"] = "Jowl Height",
  ["jowls spacing"] = "Jowl Spacing",
  ["lobes elevation"] = "Lobe Height",
  ["lobes size"] = "Lobe Size",
  ["lower eyelids pitch"] = "Lower Eyelid Height",
  ["lower eyelids roll"] = "Lower Eyelid Curve",
  ["lower lip middle elevation"] = "Lower Lip Middle Height",
  ["lower lip middle size"] = "Lower Lip Middle Size",
  ["lower lip sides elevation"] = "Lower Lip Side Height",
  ["lower lip sides size"] = "Lower Lip Side Size",
  ["middle brow elevation"] = "Middle Brow Height",
  ["mouth bite"] = "Mouth Bite",
  ["mouth depth"] = "Mouth Depth",
  ["mouth elevation"] = "Mouth Elevation",
  ["mouth sides depth"] = "Mouth Side Depth",
  ["mouth sides elevation"] = "Mouth Side Height",
  ["mouth sides size"] = "Mouth Side Size",
  ["mouth width"] = "Mouth Width",
  ["neck back depth"] = "Neck Back Depth",
  ["neck back width"] = "Neck Back Width",
  ["nose depth"] = "Nose Depth",
  ["nose elevation"] = "Nose Elevation",
  ["nostrils depth"] = "Nostril Depth",
  ["nostrils elevation"] = "Nostril Elevation",
  ["nostrils height"] = "Nostril Height",
  ["nostrils spacing"] = "Nostril Spacing",
  ["nostrils width"] = "Nostril Width",
  ["old"] = "Age Presets",
  ["outer brow elevation"] = "Outer Brow Height",
  ["septum elevation"] = "Septum Height",
  ["septum width"] = "Septum Width",
  ["skull back depth"] = "Skull Back Depth",
  ["skull back width"] = "Skull Back Width",
  ["skull top elevation"] = "Skull Top Height",
  ["skull top width"] = "Skull Top Width",
  ["slope depth"] = "Slope Depth",
  ["slope elevation"] = "Slope Height",
  ["slope width"] = "Slope Width",
  ["temples depth"] = "Temple Depth",
  ["temples elevation"] = "Temple Height",
  ["temples spacing"] = "Temple Spacing",
  ["tips elevation"] = "Tip Height",
  ["tips size"] = "Tip Size",
  ["tips spacing"] = "Tip Spacing",
  ["upper eyelids pitch"] = "Upper Eyelid Height",
  ["upper eyelids roll"] = "Upper Eyelid Curve",
  ["upper lip middle elevation"] = "Upper Lip Middle Height",
  ["upper lip middle size"] = "Upper Lip Middle Size",
  ["upper lip sides elevation"] = "Upper Lip Side Height",
  ["upper lip sides size"] = "Upper Lip Side Size",
}
local pitch, deep_scale = 0, 100
local pitch_available = false
local function desired_pitch()
  return math.max(-12, math.min(12, pitch + 12 * math.log(deep_scale / 100) / math.log(2)))
end
local pitched = {}
local VOICES = {
  { "MALE_WHITE", "Male 1" }, { "MALE_BLACK", "Male 2" }, { "MALE_LATINO", "Male 3" },
  { "FEMALE_WHITE", "Female 1" }, { "FEMALE_BLACK", "Female 2" }, { "FEMALE_LATINO", "Female 3" },
}

local function record(p)
  if p ~= 0 and G.player() == p then
    local ptr = wml.read_u32(p + 0x13B0)
    if ptr ~= 0 then return ptr end
  end
end

local function ready()
  local _, done = G.vint("tweak_out(pcu_is_streaming_done())")
  return done == true
end

local function argument(id)
  return type(id) == "number" and tostring(id) or string.format("%q", id)
end

local function morph_value(set, id)
  local _, value = G.vint(("tweak_out(pcr_get_morph_value(%q, %s))"):format(set, argument(id)))
  return type(value) == "number" and value >= 0 and value <= 1 and value or nil
end

local function put(set, id, value)
  local ok = G.vint(("pcr_apply_morph_value(%q, %s, %.5f)"):format(set, argument(id), value))
  local actual = ok and morph_value(set, id)
  return actual and math.abs(actual - value) < 0.005
end

local function pitch_channel(handle)
  local slot, generation = handle & 0xFF, handle >> 8
  if slot >= 128 or generation == 0 then return end
  local channel = 0x00EEB8F8 + slot * 0x19C
  if wml.read_u32(0x00EEB9AC + slot * 0x19C) == generation
    and wml.read_u32(channel) ~= 0xFFFFFFFF then return channel end
end

local function restore_pitch(handle, own)
  local channel = pitch_channel(handle)
  if channel and math.abs(wml.read_f32(channel + 0x28) - own.last) < 0.001 then
    local ptr = wml.buffer(15)
    wml.write_u32(ptr, handle)
    wml.callx(0x004800C0, { ecx = ptr }, wml.f2u(own.original))
  end
end

function B.update(p)
  local amount = B.enabled ~= false and desired_pitch() or 0
  pitch_available = type(wml.voice_pitch) == "function" and wml.voice_pitch(amount) == true
  local wanted = p ~= 0 and amount ~= 0 and B.enabled ~= false and pitch_available
  local actor = p ~= 0 and wml.read_u32(p + 0x44) or 0
  local active = {}
  local count = math.min(wml.read_u32(0x01450408), 32)
  local function apply_pitch(speaker, pointer)
    local handle = wml.read_u32(pointer)
    local channel = pitch_channel(handle)
    if channel then
      local own = pitched[handle]
      local private = pitch_available and select(2, wml.voice_pitch(amount, handle)) == true
      if wanted and private and speaker == actor and wml.read_u32(channel + 0xA4) == 1 then
        if own and own.actor ~= actor then restore_pitch(handle, own) own = nil end
        own = own or { original = wml.read_f32(channel + 0x28), actor = actor }
        local value = math.max(-1, math.min(1, own.original + amount / 12))
        wml.callx(0x004800C0, { ecx = pointer }, wml.f2u(value))
        own.last, pitched[handle], active[handle] = value, own, true
      end
    end
  end
  for i = 0, count - 1 do
    local row = 0x027D83C8 + i * 0x18
    apply_pitch(wml.read_u32(row), row + 8)
  end
  for i = 0, 15 do
    local row = 0x02E7CC60 + i * 0x24
    if (wml.read_u8(row + 0x1C) & 1) ~= 0 and wml.read_u32(row + 4) == 1 then
      apply_pitch(wml.read_u32(row), row + 0x10)
    end
  end
  for handle, own in pairs(pitched) do
    if not active[handle] then restore_pitch(handle, own) pitched[handle] = nil end
  end
  if preview_skin then preview_skin() end
  if not restore then return end
  if record(p) ~= restore.owner or p ~= restore.p or wml.read_u32(p + 0x44) ~= restore.actor then restore = nil return end
  if not G.playing(p) or not ready() then return end
  if restore.skin ~= nil then
    local ok = G.vint(("pcr_change_skin_color(%d)"):format(restore.skin))
    if ok then restore = nil end
    return
  end
  for i, entry in pairs(restore.values) do
    if not put(entry.set, entry.id, entry.value) then return end
    restore.values[i] = nil
    if not ready() then return end
  end
  restore = nil
end

local function catalog(set)
  local report = set and ("pcr_report_avail_morphs(%q, \"TWK_body_add\")"):format(set)
    or 'pcr_report_skin_colors("TWK_body_add")'
  local args = set and "id, crc, name, value" or "id, swatch, crc, name, current"
  local _, count = G.vint(([[
    local list, count = {}, 0
    rawset(_G, "TWK_body_add", function(%s)
      count = count + 1
      list[count] = { id, crc or false, name or false, %s }
    end)
    %s
    rawset(_G, "TWK_body_add", nil)
    rawset(_G, "TWK_body_list", list)
    tweak_out(count)
  ]]):format(args, set and "false" or "current == true", report))
  if type(count) ~= "number" then return {} end
  local entries = {}
  -- Keep each bridge call below its 128-result limit, including nil labels.
  for first = 1, count, 30 do
    local batch = table.pack(G.vint(([[
      local list = rawget(_G, "TWK_body_list")
      for i = %d, %d do
        local row = list[i]
        tweak_out(row[1], row[2], row[3], row[4])
      end
    ]]):format(first, math.min(first + 29, count))))
    for i = 2, batch.n, 4 do
      local id, crc, name, current = batch[i], batch[i + 1], batch[i + 2], batch[i + 3]
      if (type(id) == "number" and id >= 0 and id % 1 == 0) or type(id) == "string" then
        local label = (type(crc) == "number" and LABELS[crc & 0xFFFFFFFF])
          or (type(name) == "string" and (NAME_LABELS[name:lower()] or name))
          or ((set and "Control " or "Skin color ") .. tostring(type(id) == "number" and id + 1 or id))
        entries[#entries + 1] = { id, label, current == true }
      end
    end
  end
  G.vint('rawset(_G, "TWK_body_list", nil)')
  return B.display_names(entries)
end

-- The names the plastic surgeon shows: each control's DisplayName key
-- (player_creation.xtbl, data/morph_display.lua) turned into text by the
-- game's own string table (vint_insert_values_in_string, as cellphone.lua
-- does). A key the game can't resolve falls back to the control name in
-- Title Case, never the raw internal name.
local DISPLAY = require("data.morph_display")
local shown = {}
local function title_case(text)
  return (text:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end
function B.display_names(entries)
  local want, keys = {}, {}
  for _, entry in ipairs(entries) do
    local key = type(entry[2]) == "string" and DISPLAY[entry[2]]
    if key and key:find("^[%u%d_]+$") and shown[key] == nil and not want[key] then
      want[key] = true
      keys[#keys + 1] = key
    end
  end
  for first = 1, #keys, 40 do
    local parts = {}
    for i = first, math.min(first + 39, #keys) do
      parts[#parts + 1] = string.format("%q", keys[i])
    end
    local got = table.pack(G.vint(([[
      local f, try, kind = rawget(_G, "vint_insert_values_in_string"), rawget(_G, "pcall"), rawget(_G, "type")
      local keys = { %s }
      for i = 1, %d do
        local ok, text = false, nil
        if f then ok, text = try(f, "{0}", { [0] = keys[i] }) end
        tweak_out(ok and kind(text) == "string" and text or false)
      end
    ]]):format(table.concat(parts, ", "), #parts)))
    for i = first, math.min(first + 39, #keys) do
      local text = got[i - first + 2]
      shown[keys[i]] = type(text) == "string" and text ~= "" and text ~= keys[i]
        and not text:find("^[%u%d_]+$") and text or false
    end
  end
  for _, entry in ipairs(entries) do
    local name = entry[2]
    if type(name) == "string" then
      local key = DISPLAY[name]
      entry[2] = (key and shown[key]) or (key and not key:find("^[%u%d_]+$") and key) or title_case(name)
    end
  end
  return entries
end

function B.morph_page(p, set, title, entries)
  local owner = record(p)
  local actor = wml.read_u32(p + 0x44)
  if not owner or not G.playing(p) or restore or not ready() then return "Wait until your character is ready" end
  local rows, saved, applied, specs = {}, {}, {}, {}
  for _, entry in ipairs(entries or catalog(set)) do
    local id, label, group = entry[1], entry[2], entries and entry[3] or set
    group = type(group) == "string" and group or set
    local initial = morph_value(group, id)
    if initial then
      local index = #specs + 1
      specs[index] = { id = id, set = group }
      saved[index], applied[index] = initial, initial
      rows[#rows + 1] = { label = label, kind = "value", min = 0, max = 100,
        v = initial * 100, default = initial * 100, step = 1,
        fmt = function(v) return string.format("%.0f", v) end,
        help = "Adjust to preview. Return offers Save Changes.",
        change = function(_, _, _, row)
          local value = row.v / 100
          if record(p) == owner and wml.read_u32(p + 0x44) == actor and G.playing(p) and ready() and put(group, id, value) then
            applied[index] = value
          else
            row.v = applied[index] * 100
          end
        end }
    end
  end
  if #rows == 0 then return "No controls are available for this part of the character" end
  local function changes()
    local changed = {}
    for i, value in ipairs(applied) do
      if math.abs(value - saved[i]) > 0.0001 then
        changed[i] = { set = specs[i].set, id = specs[i].id, value = saved[i] }
      end
    end
    return changed
  end
  return { title = title, rows = rows, dirty = function() return next(changes()) ~= nil end,
    accept = function()
      if record(p) ~= owner or wml.read_u32(p + 0x44) ~= actor or not G.playing(p) or not ready() then return "Wait for the preview to finish" end
      for i, value in ipairs(applied) do saved[i] = value end
    end,
    back = function()
      local values = changes()
      if next(values) then
        restore = { p = p, owner = owner, actor = actor, values = values }
        B.update(p)
      end
    end }
end

function B.skin_page(p)
  local owner = record(p)
  local actor = wml.read_u32(p + 0x44)
  if not owner or not G.playing(p) or restore or not ready() then return "Wait until your character is ready" end
  local entries, kept, cursor = catalog(), nil, 1
  for i, entry in ipairs(entries) do
    if entry[3] then kept, cursor = entry[1], i end
  end
  if kept == nil then return "Couldn't read the current skin color" end
  local wanted, submitted, closed = kept, kept, false
  local function valid()
    return record(p) == owner and wml.read_u32(p + 0x44) == actor and G.playing(p)
  end
  local function preview()
    if not closed and wanted ~= submitted and valid() and ready() then
      if G.vint(("pcr_change_skin_color(%d)"):format(wanted)) then submitted = wanted end
    end
  end
  local function accept()
    preview()
    if not valid() then return "Can't apply skin color right now" end
    if wanted ~= submitted or not ready() then return "Wait for the skin color to finish loading" end
    for _, entry in ipairs(catalog()) do
      if entry[1] == wanted and entry[3] then kept = wanted return end
    end
    return "Couldn't apply this skin color"
  end
  local rows = {}
  for i, entry in ipairs(entries) do
    local function choose() wanted = entry[1] preview() end
    rows[i] = { label = entry[2], kind = "action", hover = choose,
      help = "Up and Down preview. Accept keeps this color. Back offers Save Changes.",
      run = function() choose() return accept() or "Skin color applied" end }
  end
  preview_skin = preview
  return { title = "Skin Color", rows = rows, cursor = cursor,
    dirty = function() return wanted ~= kept or submitted ~= kept end,
    accept = accept,
    back = function()
      closed = true
      if preview_skin == preview then preview_skin = nil end
      if submitted ~= kept and valid() then
        restore = { p = p, owner = owner, actor = actor, skin = kept }
        B.update(p)
      end
    end }
end

function B.type_page(p)
  local page = B.morph_page(p, "global body", "Body Type", {
    { "body gender", "Gender", "global gender" },
    { "body fat", "Fat" }, { "body muscle", "Muscle" }, { "old", "Age" },
  })
  if type(page) == "table" then
    page.rows[#page.rows + 1] = { label = "Skin Color", kind = "page", help = "Preview skin colors live.",
      open = function() return B.skin_page(p) end }
  end
  return page
end

function B.voice_page(F, p)
  local owner = record(p)
  local actor = wml.read_u32(p + 0x44)
  local _, current = G.vint("tweak_out(pcr_get_current_voice_number())")
  if not owner or not G.playing(p) or type(current) ~= "number" or not VOICES[current + 1] then
    return "No stock voice is available for this character"
  end
  local options = {}
  for i, voice in ipairs(VOICES) do options[i] = voice[2] end
  local choice = { label = "Character voice", kind = "choice", options = options, v = current + 1,
    help = "Choose from the six stock voices. Preview or apply the selected voice." }
  return { title = "Voice", rows = { choice,
    { label = "Voice pitch", kind = "value", min = -12, max = 12, default = 0, v = pitch, step = 1,
      fmt = function(v) return string.format("%+.0f semitones", v) end,
      help = function()
        return pitch_available and "Player only, up to one octave down or up. Start a new preview after changing pitch."
          or "Player voice pitch is unavailable: the private audio hook has not been loaded."
      end,
      change = function(_, _, _, row) pitch = row.v B.update(p) end },
    { label = "Deep voice scale", kind = "value", min = 50, max = 100, default = 100, v = deep_scale, step = 1,
      fmt = function(v) return string.format("%.0f%%", v) end,
      help = "50% is one octave deeper. Combines with Voice pitch; the total stays within one octave either way.",
      change = function(_, _, _, row) deep_scale = row.v B.update(p) end },
    { label = "Preview voice", kind = "action", run = function()
        if record(p) ~= owner or wml.read_u32(p + 0x44) ~= actor or not G.playing(p) then return "Voice preview needs your character on foot" end
        local _, live = G.lua("tweak_out(character_get_persona(LOCAL_PLAYER))")
        G.vint(("pcr_set_voice(%q, true)"):format(VOICES[choice.v][1]))
        if type(live) == "string" and live ~= "" then
          G.lua("character_set_persona(LOCAL_PLAYER, %s)", live)
        end
      end },
    { label = "Apply voice", kind = "action", run = function()
        if record(p) ~= owner or wml.read_u32(p + 0x44) ~= actor or not G.playing(p) then return "Voice selection needs your character on foot" end
        local voice = VOICES[choice.v]
        local ok = G.vint(("pcr_set_voice(%q, false)"):format(voice[1]))
        local _, applied = G.vint("tweak_out(pcr_get_current_voice_number())")
        if not ok or applied ~= choice.v - 1 then return "Couldn't apply this voice" end
        G.lua("T.own_persona = character_get_persona(LOCAL_PLAYER)")
        F.voice_chosen = nil
        return voice[2] .. " applied"
      end },
  } }
end

return B
