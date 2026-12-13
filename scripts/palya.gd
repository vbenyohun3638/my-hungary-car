class_name Palya
extends Node3D
# A Balaton körüli pálya (Bence vázlatai, 2026-12-12 és 12-13): a Balaton (domborzattal, vízzel), körülötte
# aszfaltos országút (északon nyugat–kelet, keleten délre fordul, délen visszajön nyugatra), földutak,
# a telektől északra a régi földút, szomszéd ház (Kádár-kocka), a déli parton falu (falu.gd).
# Lépték: a második vázlat 1 képpontja kb. 1,33 m (az elsőé 1,5 m). A telek DK sarka (x 31, z 33).
# Tengelyek: +x kelet, +z dél (a tó felé), az országút z = -369-nél fut.

var m: Node            # main.gd (a segédfüggvényei miatt: _mb, _mc, _ms, _tree2, _bush2, _texmat, _matx)

const ORSZAGUT_Z := -369.0
const ORSZAGUT_FEL := 3.25          # sávszélesség (fél útszélesség), 6,5 m-es út
const FOLDUT_FEL := 1.7             # 3,4 m-es földút
const CSATLAKOZAS := Vector2(140.5, -369.0)

# a földút: a kertkaputól (x 0, z 33) keletre a telek sarkáig, onnan észak felé, majd északkeletre az országútig
const FOLDUT_PONTOK := [Vector2(1.4, 33.0), Vector2(31.0, 33.0), Vector2(31.0, -121.0), Vector2(136.0, -294.0), Vector2(140.5, -369.0)]
const FOLDUT_R := [0.0, 8.0, 70.0, 60.0, 0.0]
# az országút: nyugaton a pálya szélén túlról indul, keleten 150 m sugarú ívvel délre fordul
# az országút a második vázlatról (képpont -> méter), Chaikin-simítással; az északi egyenes z = -369
const ORSZAGUT_PONTOK := [Vector2(-640.0, -369.0), Vector2(717.7, -369.0), Vector2(800.3, -368.0), Vector2(857.7, -353.7), Vector2(897.7, -324.3), Vector2(920.3, -284.3), Vector2(931.0, -231.0), Vector2(933.7, -144.3), Vector2(933.7, -37.7), Vector2(928.3, 29.0), Vector2(912.3, 71.7), Vector2(888.3, 109.0), Vector2(851.0, 142.3), Vector2(804.3, 169.0), Vector2(757.7, 189.0), Vector2(691.0, 206.3), Vector2(597.7, 221.0), Vector2(504.3, 227.7), Vector2(397.7, 231.7), Vector2(351.0, 239.7), Vector2(317.7, 262.3), Vector2(291.0, 295.7), Vector2(264.3, 335.7), Vector2(235.0, 369.0), Vector2(204.3, 391.7), Vector2(164.3, 405.0), Vector2(104.3, 410.3), Vector2(24.3, 419.7), Vector2(-82.3, 434.3), Vector2(-189.0, 446.3), Vector2(-455.7, 439.7), Vector2(-640.0, 438.0)]
# a többi földút (északi és keleti-déli), a falu utcái (szürke: kavicsos falusi aszfalt)
const FOLDUT_ESZAK := [Vector2(-640.0, -245.0), Vector2(-482.3, -247.0), Vector2(-229.0, -253.7), Vector2(-211.7, -271.0), Vector2(-195.7, -300.3), Vector2(-175.7, -311.0), Vector2(-135.7, -313.7), Vector2(37.7, -316.3), Vector2(137.7, -317.7), Vector2(221.7, -317.7), Vector2(232.3, -308.3), Vector2(235.0, -284.3), Vector2(248.3, -276.3), Vector2(291.0, -284.3), Vector2(357.7, -304.3), Vector2(424.3, -331.0), Vector2(477.7, -336.3), Vector2(531.0, -328.3), Vector2(561.7, -320.3), Vector2(576.3, -328.3), Vector2(581.7, -351.0), Vector2(597.7, -359.0), Vector2(704.3, -357.7), Vector2(737.7, -347.0), Vector2(755.0, -328.3), Vector2(761.7, -297.7), Vector2(760.3, -173.7), Vector2(771.0, -157.7), Vector2(800.3, -149.7), Vector2(827.0, -140.3), Vector2(837.7, -120.3), Vector2(841.7, -95.0), Vector2(867.0, -83.0), Vector2(933.0, -77.0)]
const FOLDUT_DEL := [Vector2(933.0, -76.0), Vector2(851.0, -33.7), Vector2(804.3, -32.3), Vector2(801.7, 53.0), Vector2(792.3, 79.7), Vector2(768.3, 102.3), Vector2(717.7, 117.0), Vector2(664.3, 118.3), Vector2(644.3, 110.3), Vector2(637.7, 93.0), Vector2(621.7, 83.7), Vector2(607.0, 93.0), Vector2(591.0, 115.7), Vector2(575.0, 138.3), Vector2(541.7, 143.7), Vector2(521.7, 135.7), Vector2(513.7, 113.0), Vector2(504.3, 91.7), Vector2(451.0, 85.0), Vector2(391.0, 89.0), Vector2(376.3, 98.3), Vector2(373.7, 149.0), Vector2(373.7, 182.3), Vector2(364.3, 193.0), Vector2(355.0, 185.0), Vector2(349.7, 159.7), Vector2(339.0, 145.0), Vector2(304.3, 147.7), Vector2(257.7, 157.0), Vector2(232.3, 169.0), Vector2(223.0, 195.7), Vector2(227.0, 226.3), Vector2(244.3, 239.7), Vector2(264.3, 233.0), Vector2(277.7, 211.7), Vector2(288.3, 215.7), Vector2(300.3, 249.0), Vector2(296.3, 269.0), Vector2(275.0, 278.3), Vector2(184.3, 275.7), Vector2(57.7, 279.7), Vector2(-2.3, 269.0), Vector2(-37.0, 259.7)]
const FALU_FELSO := [Vector2(-169.0, 235.7), Vector2(-149.0, 218.3), Vector2(-127.7, 207.7), Vector2(-95.7, 202.3), Vector2(-75.7, 207.7), Vector2(-53.0, 207.7), Vector2(-43.7, 213.0), Vector2(-41.0, 225.0), Vector2(-41.0, 331.7), Vector2(-39.7, 370.3), Vector2(-15.7, 402.3), Vector2(23.0, 419.7)]
const FALU_BAL := [Vector2(-125.0, 207.7), Vector2(-125.0, 331.7)]
const FALU_KOZEP := [Vector2(-75.7, 207.7), Vector2(-75.7, 331.7)]
const FALU_ALSO := [Vector2(-155.7, 323.7), Vector2(-125.0, 331.7), Vector2(-41.0, 331.7)]
const FALU_FEL := 2.4
const TEMPLOM := Vector2(-99.7, 271.7)       # a kör alakú tér közepe (a templom)
const TEMPLOM_R := Vector2(20.0, 29.3)       # a körút fél tengelyei
const KUT := Vector2(-82.3, 342.3)           # benzinkút
const KOCSMA := Vector2(-51.7, 237.0)        # kocsma
const FALU_TERULET := [-185.0, 35.0, 190.0, 432.0]   # x0, x1, z0, z1 (ide a falu.gd tesz fát)
# a Balaton partvonala (vízvonal) a vázlatról körbejárva; a háznál és a szomszédnál délebbre tolva
const TO_PART := [Vector2(761.6, -128.2), Vector2(759.5, -134.3), Vector2(756.9, -140.3), Vector2(753.8, -146.0), Vector2(750.5, -151.4), Vector2(746.8, -156.4), Vector2(742.9, -160.9), Vector2(738.8, -165.2), Vector2(734.5, -169.4), Vector2(729.9, -173.4), Vector2(725.1, -177.3), Vector2(720.1, -181.1), Vector2(715.2, -184.9), Vector2(710.2, -188.6), Vector2(705.3, -192.2), Vector2(700.5, -195.4), Vector2(695.7, -198.2), Vector2(690.9, -200.9), Vector2(686.2, -203.7), Vector2(681.4, -206.8), Vector2(676.6, -210.0), Vector2(671.8, -213.5), Vector2(667.1, -217.3), Vector2(662.4, -221.7), Vector2(657.7, -226.4), Vector2(653.4, -231.5), Vector2(649.4, -237.0), Vector2(646.0, -242.7), Vector2(643.1, -248.6), Vector2(640.3, -254.6), Vector2(637.4, -260.3), Vector2(634.2, -265.3), Vector2(630.4, -269.2), Vector2(625.9, -271.5), Vector2(621.0, -272.1), Vector2(616.2, -270.6), Vector2(612.0, -267.1), Vector2(609.0, -262.1), Vector2(607.2, -256.1), Vector2(606.2, -249.6), Vector2(605.7, -243.0), Vector2(605.1, -236.5), Vector2(604.4, -230.4), Vector2(603.0, -225.3), Vector2(600.5, -221.5), Vector2(596.7, -219.0), Vector2(591.8, -217.5), Vector2(586.3, -216.0), Vector2(581.4, -213.7), Vector2(577.5, -210.1), Vector2(574.5, -205.5), Vector2(572.0, -200.6), Vector2(569.5, -195.7), Vector2(566.9, -191.2), Vector2(564.1, -187.1), Vector2(560.9, -183.0), Vector2(557.4, -179.0), Vector2(553.6, -175.0), Vector2(549.7, -171.1), Vector2(545.8, -167.6), Vector2(542.0, -164.5), Vector2(538.0, -161.7), Vector2(533.6, -158.8), Vector2(528.9, -155.6), Vector2(524.0, -152.3), Vector2(519.1, -149.4), Vector2(514.1, -146.8), Vector2(509.3, -144.4), Vector2(504.6, -141.8), Vector2(500.0, -138.8), Vector2(495.7, -135.8), Vector2(491.6, -133.7), Vector2(487.7, -133.4), Vector2(483.6, -134.7), Vector2(479.3, -136.8), Vector2(474.9, -138.5), Vector2(470.6, -138.9), Vector2(466.6, -137.7), Vector2(462.8, -135.1), Vector2(458.8, -132.0), Vector2(454.1, -129.6), Vector2(448.9, -128.7), Vector2(443.6, -129.1), Vector2(438.5, -130.2), Vector2(433.9, -130.8), Vector2(430.1, -130.2), Vector2(427.2, -128.0), Vector2(425.5, -124.5), Vector2(424.3, -120.6), Vector2(423.2, -116.9), Vector2(421.2, -113.7), Vector2(418.0, -111.5), Vector2(413.4, -110.3), Vector2(407.9, -109.8), Vector2(402.0, -109.6), Vector2(396.2, -109.3), Vector2(390.8, -108.5), Vector2(385.9, -106.9), Vector2(381.3, -104.3), Vector2(376.6, -100.9), Vector2(371.9, -97.4), Vector2(367.1, -94.3), Vector2(362.3, -91.8), Vector2(357.6, -89.6), Vector2(352.9, -86.9), Vector2(348.6, -83.5), Vector2(345.2, -79.6), Vector2(343.0, -75.3), Vector2(342.2, -70.9), Vector2(342.7, -66.9), Vector2(344.8, -63.6), Vector2(348.3, -60.9), Vector2(352.7, -58.6), Vector2(357.5, -56.3), Vector2(362.3, -53.4), Vector2(366.7, -49.8), Vector2(370.8, -45.6), Vector2(374.2, -41.1), Vector2(376.5, -36.8), Vector2(377.2, -32.7), Vector2(376.9, -28.7), Vector2(376.1, -24.3), Vector2(375.9, -19.5), Vector2(376.5, -14.7), Vector2(377.2, -10.0), Vector2(377.4, -5.7), Vector2(376.7, -1.5), Vector2(375.5, 2.7), Vector2(374.0, 7.2), Vector2(371.9, 11.8), Vector2(369.1, 16.0), Vector2(365.5, 19.0), Vector2(361.7, 19.9), Vector2(357.7, 18.9), Vector2(353.7, 16.5), Vector2(349.7, 13.2), Vector2(345.7, 9.3), Vector2(341.7, 4.9), Vector2(337.7, 0.3), Vector2(333.7, -4.3), Vector2(330.0, -9.0), Vector2(326.6, -13.6), Vector2(323.9, -18.1), Vector2(321.8, -22.8), Vector2(320.4, -27.7), Vector2(319.8, -32.9), Vector2(319.2, -38.0), Vector2(317.9, -42.6), Vector2(315.5, -46.3), Vector2(311.9, -48.9), Vector2(307.5, -50.3), Vector2(302.4, -50.2), Vector2(296.8, -48.7), Vector2(291.0, -46.3), Vector2(285.1, -43.7), Vector2(279.4, -41.5), Vector2(273.8, -39.5), Vector2(268.4, -37.3), Vector2(263.0, -34.4), Vector2(257.7, -31.0), Vector2(252.4, -27.6), Vector2(247.2, -24.9), Vector2(242.2, -23.1), Vector2(237.3, -22.0), Vector2(232.5, -20.8), Vector2(228.1, -19.0), Vector2(224.0, -16.6), Vector2(220.4, -13.5), Vector2(216.9, -10.4), Vector2(212.9, -7.8), Vector2(208.2, -6.0), Vector2(202.5, -5.2), Vector2(196.3, -5.2), Vector2(190.1, -5.7), Vector2(184.2, -6.6), Vector2(178.6, -7.9), Vector2(173.1, -9.1), Vector2(167.6, -10.2), Vector2(161.8, -11.1), Vector2(155.8, -11.8), Vector2(149.6, -12.1), Vector2(143.5, -12.0), Vector2(138.0, -11.2), Vector2(133.5, -9.8), Vector2(129.7, -8.0), Vector2(126.2, -6.8), Vector2(122.4, -7.0), Vector2(118.1, -8.5), Vector2(113.5, -10.3), Vector2(108.7, -11.0), Vector2(103.6, -9.0), Vector2(98.3, -3.6), Vector2(92.6, 3.9), Vector2(86.7, 11.8), Vector2(80.8, 19.6), Vector2(75.2, 27.1), Vector2(69.7, 34.0), Vector2(64.3, 34.0), Vector2(59.1, 34.0), Vector2(53.9, 34.0), Vector2(49.1, 34.0), Vector2(44.6, 34.7), Vector2(40.4, 38.2), Vector2(36.4, 45.4), Vector2(32.5, 56.6), Vector2(28.9, 58.0), Vector2(26.0, 58.0), Vector2(23.7, 58.5), Vector2(21.2, 59.7), Vector2(17.9, 61.7), Vector2(13.4, 63.6), Vector2(7.8, 64.9), Vector2(1.6, 65.5), Vector2(-4.8, 65.7), Vector2(-10.9, 65.4), Vector2(-16.7, 64.7), Vector2(-22.2, 63.6), Vector2(-27.5, 62.2), Vector2(-32.7, 60.7), Vector2(-38.0, 59.4), Vector2(-43.7, 58.5), Vector2(-49.7, 58.1), Vector2(-55.7, 58.0), Vector2(-61.3, 58.3), Vector2(-66.1, 59.3), Vector2(-69.9, 61.2), Vector2(-72.8, 64.0), Vector2(-75.4, 67.4), Vector2(-78.6, 70.6), Vector2(-82.8, 73.5), Vector2(-88.0, 75.8), Vector2(-93.7, 77.4), Vector2(-99.4, 78.4), Vector2(-105.0, 78.9), Vector2(-110.6, 79.1), Vector2(-116.4, 79.0), Vector2(-122.5, 78.5), Vector2(-128.6, 77.6), Vector2(-134.6, 76.5), Vector2(-140.2, 75.6), Vector2(-145.7, 75.5), Vector2(-151.0, 76.7), Vector2(-155.9, 79.4), Vector2(-160.3, 83.5), Vector2(-164.3, 88.5), Vector2(-168.4, 93.5), Vector2(-172.9, 97.8), Vector2(-178.1, 100.8), Vector2(-184.0, 102.2), Vector2(-190.1, 102.1), Vector2(-196.1, 100.8), Vector2(-201.5, 98.4), Vector2(-206.4, 95.0), Vector2(-210.8, 91.1), Vector2(-215.2, 86.9), Vector2(-219.6, 83.0), Vector2(-224.2, 79.7), Vector2(-229.1, 77.1), Vector2(-234.0, 75.6), Vector2(-238.6, 75.3), Vector2(-242.7, 76.1), Vector2(-246.1, 78.3), Vector2(-249.3, 81.2), Vector2(-252.9, 84.0), Vector2(-257.0, 85.7), Vector2(-261.3, 85.9), Vector2(-265.3, 84.4), Vector2(-268.9, 81.4), Vector2(-272.3, 76.9), Vector2(-275.8, 71.7), Vector2(-279.6, 66.7), Vector2(-284.1, 62.7), Vector2(-289.5, 60.2), Vector2(-295.4, 58.6), Vector2(-301.3, 57.2), Vector2(-306.9, 55.8), Vector2(-312.2, 54.6), Vector2(-317.5, 54.5), Vector2(-322.4, 56.3), Vector2(-326.8, 59.8), Vector2(-330.9, 64.3), Vector2(-334.9, 69.1), Vector2(-339.1, 73.4), Vector2(-343.3, 77.4), Vector2(-347.5, 81.4), Vector2(-351.6, 85.6), Vector2(-355.6, 89.8), Vector2(-359.4, 94.0), Vector2(-362.9, 98.2), Vector2(-366.1, 102.3), Vector2(-368.8, 106.6), Vector2(-371.4, 111.0), Vector2(-373.9, 115.7), Vector2(-376.8, 120.2), Vector2(-380.3, 124.1), Vector2(-384.4, 126.9), Vector2(-389.1, 128.1), Vector2(-394.0, 127.4), Vector2(-398.8, 125.0), Vector2(-403.3, 121.9), Vector2(-407.6, 118.7), Vector2(-412.1, 115.7), Vector2(-417.0, 113.0), Vector2(-422.5, 110.3), Vector2(-428.5, 107.7), Vector2(-434.8, 104.9), Vector2(-440.8, 102.0), Vector2(-446.4, 98.7), Vector2(-451.2, 95.0), Vector2(-455.6, 91.0), Vector2(-459.7, 87.3), Vector2(-463.7, 84.0), Vector2(-467.8, 81.2), Vector2(-472.2, 78.6), Vector2(-476.7, 76.3), Vector2(-481.5, 74.3), Vector2(-486.3, 72.9), Vector2(-491.2, 72.2), Vector2(-496.0, 72.2), Vector2(-500.8, 72.9), Vector2(-505.3, 74.4), Vector2(-509.6, 76.9), Vector2(-513.6, 80.3), Vector2(-517.1, 84.8), Vector2(-520.3, 90.0), Vector2(-522.9, 95.7), Vector2(-525.2, 101.4), Vector2(-527.0, 107.1), Vector2(-528.5, 112.5), Vector2(-529.7, 117.8), Vector2(-530.5, 123.1), Vector2(-531.1, 128.6), Vector2(-531.3, 134.7), Vector2(-531.2, 141.1), Vector2(-531.1, 147.7), Vector2(-530.9, 154.3), Vector2(-530.6, 160.9), Vector2(-530.0, 167.3), Vector2(-528.7, 173.1), Vector2(-526.6, 178.2), Vector2(-523.6, 182.6), Vector2(-519.7, 185.9), Vector2(-515.1, 188.2), Vector2(-509.9, 189.5), Vector2(-504.2, 190.1), Vector2(-498.3, 190.3), Vector2(-492.3, 190.3), Vector2(-486.5, 190.2), Vector2(-480.8, 189.9), Vector2(-475.7, 189.3), Vector2(-471.0, 188.2), Vector2(-466.2, 187.1), Vector2(-461.0, 186.1), Vector2(-455.2, 185.4), Vector2(-448.9, 185.2), Vector2(-442.4, 185.4), Vector2(-436.0, 186.3), Vector2(-429.8, 187.8), Vector2(-423.7, 189.8), Vector2(-417.8, 192.3), Vector2(-412.0, 195.1), Vector2(-406.5, 198.4), Vector2(-401.0, 201.9), Vector2(-395.7, 205.7), Vector2(-390.4, 209.3), Vector2(-385.1, 212.8), Vector2(-380.1, 215.7), Vector2(-375.6, 218.1), Vector2(-371.4, 220.3), Vector2(-367.4, 222.5), Vector2(-363.0, 224.7), Vector2(-358.0, 226.7), Vector2(-352.5, 228.6), Vector2(-346.6, 230.6), Vector2(-340.5, 232.8), Vector2(-334.3, 234.7), Vector2(-328.0, 236.2), Vector2(-321.7, 237.3), Vector2(-315.3, 238.2), Vector2(-309.0, 239.0), Vector2(-302.7, 239.8), Vector2(-296.3, 240.6), Vector2(-289.9, 241.2), Vector2(-283.4, 241.6), Vector2(-276.8, 241.5), Vector2(-270.0, 241.1), Vector2(-263.2, 240.5), Vector2(-256.4, 240.0), Vector2(-249.6, 239.4), Vector2(-242.8, 238.8), Vector2(-236.0, 238.1), Vector2(-229.3, 237.4), Vector2(-222.9, 236.3), Vector2(-216.6, 234.9), Vector2(-210.6, 233.2), Vector2(-204.8, 231.5), Vector2(-199.0, 229.8), Vector2(-193.4, 228.2), Vector2(-188.1, 226.6), Vector2(-182.9, 224.8), Vector2(-177.7, 222.9), Vector2(-172.5, 220.7), Vector2(-167.4, 218.3), Vector2(-162.8, 215.2), Vector2(-159.0, 211.8), Vector2(-155.8, 208.2), Vector2(-152.9, 204.8), Vector2(-149.7, 201.5), Vector2(-145.8, 198.4), Vector2(-141.1, 196.0), Vector2(-135.8, 194.4), Vector2(-130.2, 193.3), Vector2(-124.9, 192.3), Vector2(-120.0, 191.3), Vector2(-115.5, 190.4), Vector2(-110.9, 189.5), Vector2(-106.0, 188.3), Vector2(-100.7, 186.9), Vector2(-94.9, 185.6), Vector2(-88.8, 184.5), Vector2(-82.4, 183.6), Vector2(-76.3, 182.7), Vector2(-70.9, 181.7), Vector2(-66.3, 180.7), Vector2(-62.0, 179.7), Vector2(-57.6, 178.7), Vector2(-53.0, 177.7), Vector2(-48.2, 176.8), Vector2(-43.3, 175.8), Vector2(-38.5, 174.7), Vector2(-33.4, 173.4), Vector2(-28.0, 172.1), Vector2(-22.3, 170.8), Vector2(-16.3, 169.7), Vector2(-10.5, 168.4), Vector2(-5.1, 166.8), Vector2(-0.4, 164.6), Vector2(3.5, 162.0), Vector2(7.1, 159.7), Vector2(10.9, 158.6), Vector2(15.0, 158.2), Vector2(19.3, 158.0), Vector2(24.1, 157.6), Vector2(29.4, 157.2), Vector2(35.1, 157.1), Vector2(41.0, 157.0), Vector2(47.0, 156.9), Vector2(52.7, 156.6), Vector2(58.1, 155.7), Vector2(62.8, 154.2), Vector2(67.1, 152.9), Vector2(71.8, 152.5), Vector2(77.2, 152.6), Vector2(83.3, 152.6), Vector2(89.7, 152.0), Vector2(96.3, 151.0), Vector2(103.0, 149.9), Vector2(109.7, 149.0), Vector2(116.2, 148.2), Vector2(122.5, 147.5), Vector2(128.4, 146.7), Vector2(133.7, 145.7), Vector2(138.6, 144.8), Vector2(143.4, 143.9), Vector2(148.3, 142.9), Vector2(153.2, 141.7), Vector2(158.3, 140.6), Vector2(163.5, 139.6), Vector2(168.3, 138.5), Vector2(172.8, 137.0), Vector2(177.3, 135.4), Vector2(182.5, 134.1), Vector2(188.3, 133.1), Vector2(194.2, 131.8), Vector2(199.5, 130.3), Vector2(204.1, 128.9), Vector2(208.5, 127.7), Vector2(212.9, 126.6), Vector2(217.6, 125.5), Vector2(222.6, 124.3), Vector2(228.0, 123.0), Vector2(233.8, 121.4), Vector2(239.7, 119.6), Vector2(245.8, 117.7), Vector2(251.9, 115.9), Vector2(258.0, 114.2), Vector2(263.8, 112.5), Vector2(269.5, 110.5), Vector2(275.0, 108.4), Vector2(280.3, 106.3), Vector2(285.7, 104.5), Vector2(291.2, 102.6), Vector2(296.8, 100.7), Vector2(302.2, 98.6), Vector2(307.2, 96.7), Vector2(311.5, 95.1), Vector2(315.4, 93.6), Vector2(319.2, 92.0), Vector2(323.1, 90.3), Vector2(327.1, 88.3), Vector2(331.2, 85.9), Vector2(335.2, 83.3), Vector2(339.4, 80.8), Vector2(344.1, 79.1), Vector2(349.2, 78.0), Vector2(354.5, 76.6), Vector2(359.6, 74.6), Vector2(364.1, 71.7), Vector2(367.7, 68.0), Vector2(370.3, 63.8), Vector2(371.9, 59.1), Vector2(372.9, 54.1), Vector2(373.6, 49.1), Vector2(374.6, 44.6), Vector2(376.6, 41.2), Vector2(380.0, 39.3), Vector2(384.6, 38.6), Vector2(389.9, 38.6), Vector2(395.7, 39.0), Vector2(401.9, 39.7), Vector2(408.4, 40.3), Vector2(415.0, 40.8), Vector2(421.7, 40.9), Vector2(428.3, 41.0), Vector2(435.0, 41.0), Vector2(441.7, 41.0), Vector2(448.3, 40.9), Vector2(455.0, 40.6), Vector2(461.7, 40.1), Vector2(468.3, 39.4), Vector2(475.0, 38.6), Vector2(481.7, 37.8), Vector2(488.3, 37.0), Vector2(495.0, 36.2), Vector2(501.7, 35.4), Vector2(508.3, 34.6), Vector2(514.8, 33.9), Vector2(520.9, 33.4), Vector2(526.8, 33.1), Vector2(532.5, 32.7), Vector2(538.4, 32.0), Vector2(544.6, 30.9), Vector2(551.0, 29.5), Vector2(557.4, 28.1), Vector2(563.8, 26.9), Vector2(570.1, 25.9), Vector2(576.3, 25.0), Vector2(582.5, 24.1), Vector2(588.7, 23.1), Vector2(594.9, 22.0), Vector2(601.0, 20.7), Vector2(607.0, 19.2), Vector2(613.0, 17.7), Vector2(618.9, 16.1), Vector2(624.7, 14.4), Vector2(630.1, 12.6), Vector2(635.2, 10.7), Vector2(639.9, 8.8), Vector2(644.4, 7.1), Vector2(649.0, 5.6), Vector2(653.6, 4.0), Vector2(658.2, 2.3), Vector2(662.7, 0.6), Vector2(667.2, -1.1), Vector2(672.1, -3.0), Vector2(677.4, -5.5), Vector2(683.0, -8.4), Vector2(688.7, -11.7), Vector2(694.1, -15.1), Vector2(699.1, -18.5), Vector2(703.5, -21.6), Vector2(707.4, -24.3), Vector2(710.7, -26.6), Vector2(713.6, -28.7), Vector2(716.4, -30.9), Vector2(719.4, -33.4), Vector2(722.9, -36.4), Vector2(726.6, -39.9), Vector2(730.3, -43.6), Vector2(733.4, -47.3), Vector2(736.1, -50.8), Vector2(738.8, -54.2), Vector2(741.9, -58.0), Vector2(745.1, -62.6), Vector2(748.2, -67.7), Vector2(750.9, -72.7), Vector2(753.1, -77.4), Vector2(755.0, -81.7), Vector2(756.7, -86.0), Vector2(758.3, -90.4), Vector2(759.8, -94.9), Vector2(761.2, -99.6), Vector2(762.5, -104.7), Vector2(763.3, -110.2), Vector2(763.5, -116.0), Vector2(762.9, -122.1)]
# domborzat-rács (4 m): a tó medre; a garázs szerelőaknájánál lyukas
const GX0 := -680.0
const GZ0 := -472.0
const GL := 4.0
const GNX := 440
const GNZ := 250
const VIZ_Y := -0.35

# a szomszéd telke és háza
const SZ_TELEK := [37.0, 63.0, -6.0, 26.0]     # x0, x1, z0, z1
const SZ_HAZ := [45.0, 55.0, 1.0, 11.0]

var foldut := {}
var orszagut := {}
var foldutak := []                   # további földutak (Dictionary)
var falu_utak := []                  # falu utcái (Dictionary), az utolsó a templom körüli körút
var _sdf := PackedFloat32Array()      # előjeles távolság a parttól (+ a tóban), rácspontonként
var _to_poly := PackedVector2Array()
var _ut_racs := {}                   # 3 m-es cellák: a legközelebbi útszél távolsága (fák helyéhez)
const RACS := 3.0
var _fu_cellak := {}                 # 1 m-es cellák, ahol nem nőhet fű (földút)
var _mat_cache := {}
var _fak: Node3D

func elokeszit() -> void:
	foldut = _lekerekit(FOLDUT_PONTOK, FOLDUT_R, 1.5)
	orszagut = _simit(ORSZAGUT_PONTOK, 4, 2.0)
	for pl in [FOLDUT_ESZAK, FOLDUT_DEL]:
		foldutak.append(_simit(pl, 4, 1.5))
	for pl in [FALU_FELSO, FALU_BAL, FALU_KOZEP, FALU_ALSO]:
		falu_utak.append(_simit(pl, 3, 1.5))
	var ov := []
	for k in range(73):
		var a := TAU * float(k) / 72.0
		ov.append(TEMPLOM + Vector2(cos(a) * TEMPLOM_R.x, sin(a) * TEMPLOM_R.y))
	falu_utak.append(_simit(ov, 0, 1.5))
	_to_poly = PackedVector2Array(TO_PART)
	_sdf_szamol()
	_racs_epit()
	var pts: PackedVector2Array = foldut.p
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var n := maxi(1, int(ceil(a.distance_to(b) / 0.5)))
		for k in range(n + 1):
			var p := a.lerp(b, float(k) / n)
			for dx in range(-3, 4):
				for dz in range(-3, 4):
					var c := Vector2i(int(floor(p.x)) + dx, int(floor(p.y)) + dz)
					var cp := Vector2(c.x + 0.5, c.y + 0.5)
					if cp.distance_to(p) < FOLDUT_FEL + 0.9:
						_fu_cellak[c] = true

# a main.gd fűszálai ide ne nőjenek (a földút sávja + a szomszéd háza és járdája)
func fu_tilos(x: float, z: float) -> bool:
	if _fu_cellak.has(Vector2i(int(floor(x)), int(floor(z)))):
		return true
	if x > SZ_HAZ[0] - 3.0 and x < SZ_HAZ[1] + 0.5 and z > SZ_HAZ[2] - 0.5 and z < SZ_HAZ[3] + 0.5:
		return true
	if x > SZ_TELEK[0] - 0.5 and x < 44.0 and z > 6.0 and z < 22.0:
		return true
	return false

func _racs_epit() -> void:
	var utak := [[foldut, FOLDUT_FEL], [orszagut, ORSZAGUT_FEL + 1.2]]
	for u in foldutak:
		utak.append([u, FOLDUT_FEL])
	for u in falu_utak:
		utak.append([u, FALU_FEL + 0.6])
	const R := 4
	for ut in utak:
		var pts: PackedVector2Array = ut[0].p
		var fel: float = ut[1]
		var last := Vector2(INF, INF)
		for q in pts:
			if q.distance_to(last) < 1.5:
				continue
			last = q
			var ci := int(floor(q.x / RACS))
			var cj := int(floor(q.y / RACS))
			for dj in range(-R, R + 1):
				for di in range(-R, R + 1):
					var c := Vector2i(ci + di, cj + dj)
					var d := Vector2((c.x + 0.5) * RACS, (c.y + 0.5) * RACS).distance_to(q) - fel - RACS * 0.71
					if d < float(_ut_racs.get(c, 99.0)):
						_ut_racs[c] = d

# az útszél távolsága (kb.), 10 m-en túl 99
func ut_tav(x: float, z: float) -> float:
	return float(_ut_racs.get(Vector2i(int(floor(x / RACS)), int(floor(z / RACS))), 99.0))

# fa / bokor ide kerülhet-e (utaktól és a szomszéd telkétől távol)
func szabad(x: float, z: float, tav: float) -> bool:
	if ut_tav(x, z) < tav:
		return false
	if x > SZ_TELEK[0] - tav and x < SZ_TELEK[1] + tav and z > SZ_TELEK[2] - tav and z < SZ_TELEK[3] + tav:
		return false
	if x > FALU_TERULET[0] and x < FALU_TERULET[1] and z > FALU_TERULET[2] and z < FALU_TERULET[3]:
		return false
	if part_tav(x, z) > -6.0 - tav:
		return false
	return true

# előjeles távolság a vízvonaltól (+ a tóban); a rácson kívül messze a parttól
func part_tav(x: float, z: float) -> float:
	var i := int(round((x - GX0) / GL))
	var j := int(round((z - GZ0) / GL))
	if i < 0 or j < 0 or i > GNX or j > GNZ:
		return -100.0
	return _sdf[j * (GNX + 1) + i]

func epit() -> void:
	_fak = Node3D.new()
	_fak.name = "Fak"
	add_child(_fak)
	_orszagut_epit()
	_foldut_epit(foldut, 515, true)
	for i in range(foldutak.size()):
		_foldut_epit(foldutak[i], 600 + i, false)
	_szomszed()
	var falu := Falu.new()
	falu.name = "Falu"
	falu.p = self
	falu.m = m
	add_child(falu)
	falu.epit()
	_tajkep()

# =====================================================================
#  Útvonal: töréspontok lekerekítése körívvel, egyenletes mintavétel
# =====================================================================

static func _lekerekit(pts: Array, radii: Array, step: float) -> Dictionary:
	var raw := PackedVector2Array()
	var raw_iv := PackedByteArray()
	var prev_end: Vector2 = pts[0]
	for i in range(1, pts.size()):
		var c: Vector2 = pts[i]
		var arc := PackedVector2Array()
		var seg_end := c
		if i < pts.size() - 1 and float(radii[i]) > 0.0:
			var r := float(radii[i])
			var d0 = (c - pts[i - 1]).normalized()
			var d1 := (Vector2(pts[i + 1]) - c).normalized()
			var th := acos(clampf(d0.dot(d1), -1.0, 1.0))
			if th > 0.001:
				var tl := r * tan(th / 2.0)
				var a = c - d0 * tl
				var b := c + d1 * tl
				var turn := signf(d0.cross(d1))
				var ctr = a + Vector2(-d0.y, d0.x) * turn * r
				var a0: float = (a - ctr).angle()
				var da := wrapf((b - ctr).angle() - a0, -PI, PI)
				var k := maxi(3, int(ceil(absf(da) * r / step)))
				for j in range(k + 1):
					arc.append(ctr + Vector2.from_angle(a0 + da * float(j) / k) * r)
				seg_end = a
		var L := prev_end.distance_to(seg_end)
		var k2 := maxi(1, int(ceil(L / step)))
		for j in range(k2):
			raw.append(prev_end.lerp(seg_end, float(j) / k2))
			raw_iv.append(0)
		for q in arc:
			raw.append(q)
			raw_iv.append(1)
		prev_end = arc[arc.size() - 1] if arc.size() > 0 else seg_end
	raw.append(prev_end)
	raw_iv.append(0)
	# ismétlődő pontok ki
	var p := PackedVector2Array()
	var iv := PackedByteArray()
	var cum := PackedFloat64Array()
	for i in range(raw.size()):
		if p.size() > 0 and p[p.size() - 1].distance_to(raw[i]) < 0.01:
			continue
		cum.append(0.0 if p.size() == 0 else cum[cum.size() - 1] + p[p.size() - 1].distance_to(raw[i]))
		p.append(raw[i])
		iv.append(raw_iv[i])
	return {"p": p, "iv": iv, "cum": cum}

# vonallánc simítása (Chaikin-sarokvágás), majd egyenletes mintavétel; iv = 1 ahol az út érezhetően kanyarodik
static func _simit(pts: Array, iters: int, step: float) -> Dictionary:
	var p := PackedVector2Array(pts)
	for it in range(iters):
		var q := PackedVector2Array()
		q.append(p[0])
		for i in range(p.size() - 1):
			q.append(p[i].lerp(p[i + 1], 0.25))
			q.append(p[i].lerp(p[i + 1], 0.75))
		q.append(p[p.size() - 1])
		p = q
	var out := PackedVector2Array()
	for i in range(p.size() - 1):
		var a := p[i]
		var b := p[i + 1]
		var n := maxi(1, int(ceil(a.distance_to(b) / step)))
		for k in range(n):
			var v := a.lerp(b, float(k) / n)
			if out.size() == 0 or out[out.size() - 1].distance_to(v) > step * 0.5:
				out.append(v)
	out.append(p[p.size() - 1])
	var cum := PackedFloat64Array()
	var iv := PackedByteArray()
	for i in range(out.size()):
		cum.append(0.0 if i == 0 else cum[i - 1] + out[i - 1].distance_to(out[i]))
	var w := maxi(2, int(20.0 / step))
	for i in range(out.size()):
		var a := out[maxi(i - w, 0)]
		var b := out[i]
		var c := out[mini(i + w, out.size() - 1)]
		var fordul := 0.0
		if a.distance_to(b) > 0.1 and b.distance_to(c) > 0.1:
			fordul = absf((b - a).angle_to(c - b))
		iv.append(1 if fordul > 0.12 else 0)
	return {"p": out, "iv": iv, "cum": cum}

static func _tav(pts: PackedVector2Array, q: Vector2) -> float:
	var best := INF
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		best = minf(best, q.distance_to(a + ab * t))
	return best

# pont és irány az út s hosszánál
static func _at(ut: Dictionary, s: float) -> Array:
	var cum: PackedFloat64Array = ut.cum
	var p: PackedVector2Array = ut.p
	var i := clampi(cum.bsearch(s) - 1, 0, p.size() - 2)
	var t := clampf((s - cum[i]) / maxf(cum[i + 1] - cum[i], 1e-6), 0.0, 1.0)
	return [p[i].lerp(p[i + 1], t), (p[i + 1] - p[i]).normalized()]

static func _hossz(ut: Dictionary) -> float:
	var cum: PackedFloat64Array = ut.cum
	return cum[cum.size() - 1]

# szalag az út mentén: profil = [[oldaltávolság, magasság], ...]; normál felfelé
func _szalag(st: SurfaceTool, ut: Dictionary, s0: float, s1: float, profil: Array, lepes: float = 0.0) -> void:
	var pts := []
	if lepes <= 0.0:
		var cum: PackedFloat64Array = ut.cum
		var p: PackedVector2Array = ut.p
		for i in range(p.size()):
			if cum[i] >= s0 - 0.001 and cum[i] <= s1 + 0.001:
				var t := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
				pts.append([p[i], t])
	else:
		var n := maxi(1, int(ceil((s1 - s0) / lepes)))
		for k in range(n + 1):
			pts.append(_at(ut, s0 + (s1 - s0) * float(k) / n))
	var omin: float = profil[0][0]
	var oszel: float = maxf(float(profil[profil.size() - 1][0]) - omin, 0.001)
	for i in range(pts.size() - 1):
		var pa: Vector2 = pts[i][0]
		var ta: Vector2 = pts[i][1]
		var pb: Vector2 = pts[i + 1][0]
		var tb: Vector2 = pts[i + 1][1]
		var na := Vector2(-ta.y, ta.x)
		var nb := Vector2(-tb.y, tb.x)
		for j in range(profil.size() - 1):
			var o0: float = profil[j][0]
			var o1: float = profil[j + 1][0]
			var y0: float = profil[j][1]
			var y1: float = profil[j + 1][1]
			var a := pa + na * o0
			var b := pa + na * o1
			var c := pb + nb * o0
			var d := pb + nb * o1
			var A := Vector3(a.x, y0, a.y)
			var B := Vector3(b.x, y1, b.y)
			var C := Vector3(c.x, y0, c.y)
			var D := Vector3(d.x, y1, d.y)
			var u0 := (o0 - omin) / oszel
			var u1 := (o1 - omin) / oszel
			for v in [[A, u0], [C, u0], [B, u1], [B, u1], [C, u0], [D, u1]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v[1], 0.0))
				st.add_vertex(v[0])

func _halo(st: SurfaceTool, mat: Material, utkozik: bool, arnyek: bool = false) -> MeshInstance3D:
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if arnyek else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if utkozik:
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		b.add_child(cs)
		b.add_child(mi)
		add_child(b)
	else:
		add_child(mi)
	return mi

func _uj_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

# =====================================================================
#  Anyagok, textúrák
# =====================================================================

func _anyag(kulcs: String, tex: Texture2D, tint: Color, scale_: float, rough: float, triplanar: bool = true) -> StandardMaterial3D:
	if _mat_cache.has(kulcs):
		return _mat_cache[kulcs]
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = tex
	mt.albedo_color = tint
	mt.roughness = rough
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if triplanar:
		mt.uv1_triplanar = true
		mt.uv1_world_triplanar = true
	mt.uv1_scale = Vector3(scale_, scale_, scale_)
	_mat_cache[kulcs] = mt
	return mt

# útburkolat-anyag: világkoordinátás (felülnézeti) textúra, a kamera felé kicsit előrehúzva,
# hogy messziről se villogjon/tűnjön el a talaj síkjában (mélységi pontosság). perem > 0: a szalag széle elhalványul.
const UT_SHADER := """
shader_type spatial;
render_mode cull_disabled%s;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float scale = 1.0;
uniform float rough = 0.9;
uniform float bias = 0.001;
uniform float perem = 0.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.xyz *= (1.0 - bias);
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	vec3 c = texture(tex, wpos.xz * scale).rgb * tint.rgb;
	ALBEDO = c;
	ROUGHNESS = rough;
	%s
}
"""
var _shader_cache := {}
func _ut_anyag(kulcs: String, tex: Texture2D, tint: Color, scale_: float, rough: float, bias: float, perem: float = 0.0) -> ShaderMaterial:
	if _mat_cache.has(kulcs):
		return _mat_cache[kulcs]
	var atl := perem > 0.0 or tint.a < 0.99
	if not _shader_cache.has(atl):
		var sh := Shader.new()
		var alpha_line := "float e = perem > 0.0 ? smoothstep(0.0, perem, UV.x) * (1.0 - smoothstep(1.0 - perem, 1.0, UV.x)) : 1.0; ALPHA = tint.a * e;"
		sh.code = UT_SHADER % ([", depth_draw_opaque", alpha_line] if atl else ["", ""])
		_shader_cache[atl] = sh
	var mt := ShaderMaterial.new()
	mt.shader = _shader_cache[atl]
	if tex != null:
		mt.set_shader_parameter("tex", tex)
	mt.set_shader_parameter("tint", tint)
	mt.set_shader_parameter("scale", scale_)
	mt.set_shader_parameter("rough", rough)
	mt.set_shader_parameter("bias", bias)
	mt.set_shader_parameter("perem", perem)
	_mat_cache[kulcs] = mt
	return mt

func _szin(c: Color, rough: float = 0.8, metal: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	var mt: StandardMaterial3D = m._matx(c, rough, metal, glow)
	return mt

func _noise(n: int, freq: float, seed_: int, oct: int = 4) -> Image:
	var fn := FastNoiseLite.new()
	fn.seed = seed_
	fn.frequency = freq
	fn.fractal_octaves = oct
	return fn.get_seamless_image(n, n)

var _tex_cache := {}
func _tex(kind: String) -> ImageTexture:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var img: Image
	var r := RandomNumberGenerator.new()
	r.seed = kind.hash()
	match kind:
		"aszfalt":
			var n := 256
			var a := _noise(n, 0.012, 21, 3)
			var b := _noise(n, 0.25, 22, 2)
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			for y in range(n):
				for x in range(n):
					var v := 0.30 + 0.07 * a.get_pixel(x, y).r + 0.10 * b.get_pixel(x, y).r
					var sp := r.randf()
					if sp > 0.985:
						v += 0.18
					elif sp < 0.02:
						v -= 0.08
					img.set_pixel(x, y, Color(v, v, v * 1.02))
		"vakolat":
			var n := 128
			var a := _noise(n, 0.05, 31, 3)
			var b := _noise(n, 0.5, 32, 2)
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			for y in range(n):
				for x in range(n):
					var v := 0.88 + 0.08 * a.get_pixel(x, y).r + 0.10 * b.get_pixel(x, y).r
					img.set_pixel(x, y, Color(v, v, v))
		"cserep":
			# hódfarkú cserép sorok (u: vízszintes, v: lejtő irányában)
			var n := 128
			var a := _noise(n, 0.1, 41, 3)
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			for y in range(n):
				var row := int(y / 16)
				var off := (row % 2) * 8
				for x in range(n):
					var fy := float(y % 16) / 16.0
					var tx := int((x + off) / 16)
					var fx := float((x + off) % 16) / 16.0
					var vv := 0.82 + 0.12 * float((tx * 7 + row * 3) % 5) / 4.0
					vv *= 0.85 + 0.25 * a.get_pixel(x, y).r
					# a cserép alja lekerekített, árnyékos
					var edge := absf(fx - 0.5) * 2.0
					var sh := 1.0
					if fy > 0.82 - 0.18 * edge * edge:
						sh = 0.55
					if fx < 0.06 or fx > 0.94:
						sh = minf(sh, 0.6)
					img.set_pixel(x, y, Color(0.72, 0.30, 0.18) * vv * sh)
		"drot":
			# rombusz fonatú drótháló, átlátszó hézagokkal
			var n := 64
			img = Image.create(n, n, false, Image.FORMAT_RGBA8)
			for y in range(n):
				for x in range(n):
					var d1 := absf(float((x + y) % 32) - 16.0)
					var d2 := absf(float((x - y + 64) % 32) - 16.0)
					var w := minf(16.0 - d1, 16.0 - d2)
					if w < 1.2:
						img.set_pixel(x, y, Color(1, 1, 1, 1))
					else:
						img.set_pixel(x, y, Color(0, 0, 0, 0))
		"redony":
			var n := 32
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			for y in range(n):
				for x in range(n):
					var v := 0.9 if y % 8 < 6 else 0.55
					if y % 8 == 0:
						v = 1.05
					img.set_pixel(x, y, Color(v, v, v))
		"tegla":
			var n := 64
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			for y in range(n):
				var row := int(y / 8)
				for x in range(n):
					var off := (row % 2) * 8
					var v := 0.85 + 0.15 * float(((x + off) / 16 * 5 + row * 3) % 4) / 3.0
					var c := Color(0.62, 0.30, 0.20) * v
					if y % 8 == 0 or (x + off) % 16 == 0:
						c = Color(0.75, 0.72, 0.66)
					img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex_cache[kind] = t
	return t

# =====================================================================
#  Országút (aszfalt, felfestés, padka, útjelző oszlopok)
# =====================================================================

func _orszagut_epit() -> void:
	var ut := orszagut
	var L := _hossz(ut)
	var F := ORSZAGUT_FEL
	# padka (kavics) – az aszfalt alatt is végigfut
	var st := _uj_st()
	_szalag(st, ut, 0.0, L, [[-F - 1.45, 0.0], [-F - 1.2, 0.022], [F + 1.2, 0.022], [F + 1.45, 0.0]])
	_halo(st, _ut_anyag("padka", m._tex("kavics"), Color(0.62, 0.58, 0.50), 0.8, 0.95, 0.0012), true)
	# aszfalt
	st = _uj_st()
	_szalag(st, ut, 0.0, L, [[-F - 0.12, 0.022], [-F, 0.045], [F, 0.045], [F + 0.12, 0.022]])
	_halo(st, _ut_anyag("aszfalt", _tex("aszfalt"), Color(0.78, 0.77, 0.75), 0.22, 0.9, 0.0016), true)
	# kopott keréknyomok a sávokban (kicsit sötétebb, simább)
	st = _uj_st()
	for o in [-2.35, -0.95, 0.95, 2.35]:
		_szalag(st, ut, 0.0, L, [[o - 0.35, 0.0465], [o + 0.35, 0.0465]])
	_halo(st, _ut_anyag("aszfalt_nyom", _tex("aszfalt"), Color(0.55, 0.55, 0.56, 0.45), 0.22, 0.75, 0.0019, 0.5), false)
	# felfestés: szélső vonal folytonos (a földút torkolatánál megszakad), középen szaggatott, az ívben záróvonal
	var feher := _ut_anyag("felfestes", null, Color(0.9, 0.9, 0.87), 1.0, 0.6, 0.0022)
	# torkolatok: [s, oldal (+1 jobb / -1 bal a haladási irányhoz), félszélesség]
	var torkolatok := []
	for tk in [[CSATLAKOZAS, 6.0], [Vector2(933.0, -76.5), 9.0], [Vector2(23.0, 419.7), 7.0]]:
		var sj0 := _s_pont(ut, tk[0])
		var pt0: Array = _at(ut, sj0)
		var t0: Vector2 = pt0[1]
		var side := signf((Vector2(tk[0]) - Vector2(pt0[0])).dot(Vector2(-t0.y, t0.x)))
		if side == 0.0:
			side = 1.0
		torkolatok.append([sj0, side, tk[1]])
	var sj := _s_pont(ut, CSATLAKOZAS)
	st = _uj_st()
	for sd in [-1.0, 1.0]:
		var prof := [[sd * (F - 0.26) - 0.06, 0.048], [sd * (F - 0.26) + 0.06, 0.048]]
		var szak := [[0.0, L]]
		for tk in torkolatok:
			if tk[1] != sd:
				continue
			var uj := []
			for sz in szak:
				if tk[0] - tk[2] > sz[0] and tk[0] + tk[2] < sz[1]:
					uj.append([sz[0], tk[0] - tk[2]])
					uj.append([tk[0] + tk[2], sz[1]])
					# a torkolatban szaggatott
					var q: float = tk[0] - tk[2]
					while q < tk[0] + tk[2]:
						_szalag(st, ut, q, minf(q + 1.0, tk[0] + tk[2]), prof, 1.0)
						q += 2.0
				else:
					uj.append(sz)
			szak = uj
		for sz in szak:
			_szalag(st, ut, sz[0], sz[1], prof, 2.0)
	var s := 0.0
	# középvonal
	var zar := []
	var cum: PackedFloat64Array = ut.cum
	var iv: PackedByteArray = ut.iv
	var in_arc := false
	var a0 := 0.0
	for i in range(iv.size()):
		if iv[i] == 1 and not in_arc:
			in_arc = true
			a0 = cum[i]
		elif iv[i] == 0 and in_arc:
			in_arc = false
			zar.append([a0 - 40.0, cum[i] + 40.0])
	s = 0.0
	while s < L:
		var tomor := false
		for z in zar:
			if s >= z[0] and s < z[1]:
				_szalag(st, ut, s, minf(z[1], L), [[-0.06, 0.048], [0.06, 0.048]], 1.5)
				s = z[1] + 6.0
				tomor = true
				break
		if tomor:
			continue
		var e := minf(s + 3.0, L)
		for z in zar:
			if z[0] > s and z[0] < e:
				e = z[0]
		_szalag(st, ut, s, e, [[-0.06, 0.048], [0.06, 0.048]], 1.5)
		s = e + 6.0
		for z in zar:
			if s > z[0] and s < z[1]:
				s = z[0]
	_halo(st, feher, false)

	# útjelző oszlopok 50 m-enként mindkét oldalon (a torkolatnál kihagyva)
	var oszlop := _szin(Color(0.95, 0.95, 0.93), 0.5)
	var fekete := _szin(Color(0.06, 0.06, 0.06), 0.5)
	var prizma_f := _szin(Color(0.95, 0.95, 0.95), 0.2, 0.0, 0.6)
	var prizma_p := _szin(Color(0.9, 0.12, 0.06), 0.2, 0.0, 0.8)
	s = 10.0
	while s < L:
		var kozel := false
		for tk in torkolatok:
			if absf(s - tk[0]) < 16.0:
				kozel = true
		if not kozel:
			var pt: Array = _at(ut, s)
			var p: Vector2 = pt[0]
			var t: Vector2 = pt[1]
			var nrm := Vector2(-t.y, t.x)
			var rot := rad_to_deg(atan2(t.x, t.y))
			for sd in [-1.0, 1.0]:
				var q: Vector2 = p + nrm * sd * (F + 1.0)
				var c := Vector3(q.x, 0.0, q.y)
				var o := Node3D.new()
				o.position = c
				o.rotation_degrees.y = rot
				add_child(o)
				m._mb(Vector3(0, 0.55, 0), Vector3(0.12, 1.1, 0.12), oszlop, false, Vector3.ZERO, o)
				m._mb(Vector3(0, 0.93, 0), Vector3(0.125, 0.22, 0.125), fekete, false, Vector3.ZERO, o)
				# a menetirány felé fehér, hátul piros prizma (jobb oldali oszlopon)
				m._mb(Vector3(0, 0.93, -0.066), Vector3(0.05, 0.1, 0.01), prizma_f if sd > 0 else prizma_p, false, Vector3.ZERO, o)
				m._mb(Vector3(0, 0.93, 0.066), Vector3(0.05, 0.1, 0.01), prizma_p if sd > 0 else prizma_f, false, Vector3.ZERO, o)
		s += 50.0

	# fasor és facsoportok az országút mentén
	var r := RandomNumberGenerator.new()
	r.seed = 9001
	s = 0.0
	while s < L:
		var pt: Array = _at(ut, s)
		var p: Vector2 = pt[0]
		var t: Vector2 = pt[1]
		var nrm := Vector2(-t.y, t.x)
		var fasor := p.x > 260.0 and p.x < 620.0 and p.y < -300.0
		if fasor:
			# diófasor 7 m-re az úttól, 14 m-enként
			for sd in [-1.0, 1.0]:
				var q: Vector2 = p + nrm * sd * 7.5
				if szabad(q.x, q.y, 3.0) or true:
					if absf(s - sj) > 20.0:
						_fa(Vector3(q.x, 0, q.y), "dio", r.randf_range(0.95, 1.15), int(s) * 3 + int(sd))
			s += 14.0
			continue
		if r.randf() < 0.55:
			var sd := -1.0 if r.randf() < 0.5 else 1.0
			var cnt := r.randi_range(1, 4)
			var base := p + nrm * sd * r.randf_range(9.0, 22.0)
			var kinds := ["dio", "nyir", "feny", "nyir", "alma", "feny"]
			for k in range(cnt):
				var q := base + Vector2(r.randf_range(-6, 6), r.randf_range(-6, 6))
				if szabad(q.x, q.y, 4.5):
					_fa(Vector3(q.x, 0, q.y), kinds[r.randi() % kinds.size()], r.randf_range(1.0, 1.35), int(s) * 7 + k)
			var qb := p + nrm * sd * r.randf_range(5.5, 8.0)
			if r.randf() < 0.5 and szabad(qb.x, qb.y, 0.5):
				var q := qb
				_bokor(Vector3(q.x, 0, q.y), r.randf_range(0.6, 1.0), int(s) + 11)
		s += r.randf_range(30.0, 60.0)

	# a földút torkolatánál „Elsőbbségadás kötelező” tábla (a földúton jövők jobbján)
	_elsobbseg_tabla(Vector3(CSATLAKOZAS.x + 2.6, 0, ORSZAGUT_Z + F + 2.2))
	# a többi betorkolló út végén is (a mellékútról érkezők jobbján)
	for u in [foldutak[0], foldutak[1], falu_utak[0]]:
		var pts: PackedVector2Array = u.p
		var vege: bool = u == foldutak[0] or u == falu_utak[0]
		var J: Vector2 = pts[pts.size() - 1] if vege else pts[0]
		var B: Vector2 = pts[pts.size() - 6] if vege else pts[5]
		var d := (J - B).normalized()
		var jobb := Vector2(-d.y, d.x)
		var hely := J - d * (F + 4.5) + jobb * 2.6
		_elsobbseg_tabla(Vector3(hely.x, 0, hely.y), rad_to_deg(atan2(-d.x, -d.y)))

# az út s hossza egy ponthoz legközelebb
static func _s_pont(ut: Dictionary, q: Vector2) -> float:
	var pts: PackedVector2Array = ut.p
	var cum: PackedFloat64Array = ut.cum
	var best := INF
	var bs := 0.0
	for i in range(pts.size() - 1):
		var a := pts[i]
		var ab := pts[i + 1] - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var d := q.distance_to(a + ab * t)
		if d < best:
			best = d
			bs = cum[i] + t * ab.length()
	return bs

func _elsobbseg_tabla(pos: Vector3, rot: float = 0.0) -> void:
	var o := Node3D.new()
	o.position = pos
	o.rotation_degrees.y = rot
	add_child(o)
	var cso := _szin(Color(0.6, 0.62, 0.64), 0.4, 0.7)
	m._mc(Vector3(0, 1.1, 0), 0.03, 0.03, 2.2, cso, true, Vector3.ZERO, o, 8)
	# lefelé mutató háromszög: piros szegély, fehér belső (a tábla dél felé néz)
	var st := _uj_st()
	var c := Vector3(0, 2.0, 0.04)
	for spec in [[0.45, 0.0, Color(0.78, 0.08, 0.08)], [0.33, 0.004, Color(0.96, 0.96, 0.94)]]:
		var R: float = spec[0]
		var dz: float = spec[1]
		st.set_color(spec[2])
		st.set_normal(Vector3(0, 0, 1))
		var a := c + Vector3(0, -R, dz)
		var b := c + Vector3(-R * 0.866, R * 0.5, dz)
		var d := c + Vector3(R * 0.866, R * 0.5, dz)
		for v in [a, b, d]:
			st.set_color(spec[2])
			st.set_normal(Vector3(0, 0, 1))
			st.add_vertex(v)
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.roughness = 0.5
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	o.add_child(mi)
	# hátlap (szürke fém)
	var st2 := _uj_st()
	for v in [c + Vector3(0, -0.45, -0.005), c + Vector3(0.39, 0.225, -0.005), c + Vector3(-0.39, 0.225, -0.005)]:
		st2.set_normal(Vector3(0, 0, -1))
		st2.add_vertex(v)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = st2.commit()
	mi2.material_override = cso
	o.add_child(mi2)

# =====================================================================
#  Földút (két keréknyom, füves középsáv)
# =====================================================================

func _foldut_epit(ut: Dictionary, seed_: int, telek: bool) -> void:
	var L := _hossz(ut)
	var F := FOLDUT_FEL
	var st := _uj_st()
	_szalag(st, ut, 0.0, L, [[-F - 0.35, 0.0], [-F, 0.028], [F, 0.028], [F + 0.35, 0.0]])
	_halo(st, _ut_anyag("foldut", m._tex("fold"), Color(0.58, 0.50, 0.40), 0.5, 0.97, 0.0012), true)
	# keréknyomok (sötétebb, tömörebb föld)
	st = _uj_st()
	for o in [-0.8, 0.8]:
		_szalag(st, ut, 0.0, L, [[o - 0.36, 0.031], [o, 0.031], [o + 0.36, 0.031]])
	_halo(st, _ut_anyag("keréknyom", m._tex("fold"), Color(0.45, 0.37, 0.29, 0.75), 0.7, 0.9, 0.0016, 0.45), false)
	# füves középsáv és szélek
	st = _uj_st()
	_szalag(st, ut, 3.0, L - 4.0, [[-0.42, 0.032], [0.0, 0.032], [0.42, 0.032]])
	_szalag(st, ut, 0.0, L - 4.0, [[-F - 0.4, 0.029], [-F + 0.05, 0.029], [-F + 0.45, 0.029]])
	_szalag(st, ut, 0.0, L - 4.0, [[F - 0.45, 0.029], [F - 0.05, 0.029], [F + 0.4, 0.029]])
	_halo(st, _ut_anyag("foldut_fu", m._tex("fu"), Color(0.29, 0.43, 0.18, 1.0), 0.22, 0.95, 0.002, 0.5), false)
	# fűszálak a középsávban és a széleken
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var blade := PrismMesh.new()
	blade.size = Vector3(0.03, 0.2, 0.006)
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.roughness = 0.95
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade.material = gm
	var xf := []
	var cols := []
	var s := 3.0
	while s < L - 5.0:
		var pt: Array = _at(ut, s)
		var p: Vector2 = pt[0]
		var t: Vector2 = pt[1]
		var nrm := Vector2(-t.y, t.x)
		for sor in [[0.0, 0.18, 5, 0.8], [-F - 0.05, 0.25, 4, 1.1], [F + 0.05, 0.25, 4, 1.1]]:
			var o: float = sor[0]
			for k in range(int(sor[2])):
				var q: Vector2 = p + nrm * (o + r.randf_range(-sor[1], sor[1])) + t * r.randf_range(-0.15, 0.15)
				var sc: float = r.randf_range(0.4, 1.0) * float(sor[3])
				var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.3, 0.3))
				basis = basis.scaled(Vector3(1.0, sc, 1.0))
				xf.append(Transform3D(basis, Vector3(q.x, 0.03 + 0.1 * sc, q.y)))
				cols.append(Color(0.24, 0.38, 0.13).lerp(Color(0.5, 0.55, 0.22), r.randf()))
		s += 0.3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade
	mm.instance_count = xf.size()
	for i in range(xf.size()):
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 140.0
	add_child(mmi)
	# néhány fa és bokor a földút mentén (a teleknél és a szomszédnál nem)
	var kinds := ["dio", "nyir", "alma", "szilva", "feny", "nyir"]
	s = 60.0
	var i := 0
	while s < L - 30.0:
		var pt: Array = _at(ut, s)
		var p: Vector2 = pt[0]
		var t: Vector2 = pt[1]
		var nrm := Vector2(-t.y, t.x)
		var sd := -1.0 if i % 2 == 0 else 1.0
		var q := p + nrm * sd * r.randf_range(5.0, 9.0)
		if szabad(q.x, q.y, 3.0) and (q.y < -30.0 or not telek):
			_fa(Vector3(q.x, 0, q.y), kinds[i % kinds.size()], r.randf_range(0.95, 1.25), seed_ * 13 + i)
		if r.randf() < 0.6:
			var qb := p + nrm * -sd * r.randf_range(3.2, 4.5)
			if szabad(qb.x, qb.y, 0.5) and (qb.y < -10.0 or not telek):
				_bokor(Vector3(qb.x, 0, qb.y), r.randf_range(0.5, 0.85), seed_ * 17 + i)
		s += r.randf_range(22.0, 40.0)
		i += 1

# fa a main.gd _tree2-jével, de a saját csomópontunk alá, látótávolsággal
func _fa(pos: Vector3, kind: String, sc: float, seed_: int) -> void:
	var before := m.get_child_count()
	m._tree2(pos, kind, sc, seed_)
	_athelyez(before)

func _bokor(pos: Vector3, r: float, seed_: int) -> void:
	var before := m.get_child_count()
	m._bush2(pos, r, Color(0, 0, 0, 0), seed_)
	_athelyez(before)

func _athelyez(before: int) -> void:
	var uj := []
	for i in range(before, m.get_child_count()):
		uj.append(m.get_child(i))
	for n in uj:
		m.remove_child(n)
		_fak.add_child(n)
		_lathatosag(n, 420.0)

func _lathatosag(n: Node, tav: float) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).visibility_range_end = tav
		(n as GeometryInstance3D).visibility_range_end_margin = 25.0
		(n as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for c in n.get_children():
		_lathatosag(c, tav)

# =====================================================================
#  A szomszéd: Kádár-kocka sátortetővel, drótkerítés, kapu, járda, kert
# =====================================================================

func _szomszed() -> void:
	var x0: float = SZ_HAZ[0]
	var x1: float = SZ_HAZ[1]
	var z0: float = SZ_HAZ[2]
	var z1: float = SZ_HAZ[3]
	var cx := (x0 + x1) / 2.0
	var cz := (z0 + z1) / 2.0
	var LAB := 0.9            # lábazat (magasföldszint)
	var FAL := 2.9
	var eresz := LAB + FAL
	var vakolat := _anyag("vakolat", _tex("vakolat"), Color(0.86, 0.76, 0.56), 0.6, 0.95)
	var labazat := _anyag("labazat", m._tex("kavics"), Color(0.55, 0.54, 0.52), 1.2, 0.95)
	var beton := _anyag("beton", m._tex("kavics"), Color(0.72, 0.71, 0.68), 0.9, 0.9)
	# test
	m._mb(Vector3(cx, LAB / 2.0, cz), Vector3(x1 - x0 + 0.08, LAB, z1 - z0 + 0.08), labazat, true, Vector3.ZERO, self)
	m._mb(Vector3(cx, LAB + FAL / 2.0, cz), Vector3(x1 - x0, FAL, z1 - z0), vakolat, true, Vector3.ZERO, self)
	# párkány a lábazat tetején
	m._mb(Vector3(cx, LAB + 0.03, cz), Vector3(x1 - x0 + 0.14, 0.06, z1 - z0 + 0.14), beton, false, Vector3.ZERO, self)
	# ablakok: [tengely, sík, kifelé, közép, szél, magas, alsó él]
	var ablakok := [
		["x", z1, 1.0, 47.4, 1.5, 1.4, LAB + 0.9], ["x", z1, 1.0, 52.6, 1.5, 1.4, LAB + 0.9],
		["x", z0, -1.0, 47.2, 0.7, 0.6, LAB + 1.6], ["x", z0, -1.0, 52.4, 1.2, 1.2, LAB + 1.0],
		["z", x1, 1.0, 3.6, 1.5, 1.4, LAB + 0.9], ["z", x1, 1.0, 8.4, 1.5, 1.4, LAB + 0.9],
		["z", x0, -1.0, 3.4, 1.5, 1.4, LAB + 0.9]]
	for a in ablakok:
		_ablak(a[0], a[1], a[2], a[3], a[4], a[5], a[6])
	# bejárati ajtó a nyugati oldalon, lépcső, korlát, előtető
	var dz := 8.0
	var ajto := _anyag("ajto", m._tex("deszka"), Color(0.45, 0.28, 0.15), 1.6, 0.7)
	m._mb(Vector3(x0 - 0.04, LAB + 1.05, dz), Vector3(0.06, 2.1, 1.0), ajto, false, Vector3.ZERO, self)
	var keret := _szin(Color(0.95, 0.95, 0.93), 0.5)
	for e in [[0.0, LAB + 2.14, 1.12, 0.08], [-0.54, LAB + 1.05, 0.06, 2.2], [0.54, LAB + 1.05, 0.06, 2.2]]:
		m._mb(Vector3(x0 - 0.06, e[1], dz + e[0]), Vector3(0.05, e[3], e[2]), keret, false, Vector3.ZERO, self)
	m._mb(Vector3(x0 - 0.06, LAB + 1.6, dz + 0.2), Vector3(0.04, 0.45, 0.3), _szin(Color(0.6, 0.75, 0.8, 0.6), 0.1, 0.3), false, Vector3.ZERO, self)
	m._ms(Vector3(x0 - 0.1, LAB + 1.0, dz + 0.38), Vector3(0.03, 0.03, 0.03), _szin(Color(0.8, 0.7, 0.3), 0.3, 0.9), self)
	# pihenő + 5 lépcsőfok nyugat felé
	var pih_x := x0 - 1.2
	m._mb(Vector3((x0 + pih_x) / 2.0, LAB / 2.0, dz), Vector3(x0 - pih_x, LAB, 1.6), beton, true, Vector3.ZERO, self)
	for k in range(5):
		var h := LAB * float(5 - k) / 6.0
		var xs := pih_x - 0.3 * (k + 1)
		m._mb(Vector3(xs + 0.15, h / 2.0, dz), Vector3(0.3, h, 1.3), beton, true, Vector3.ZERO, self)
	# fém korlát
	var vas := _szin(Color(0.12, 0.2, 0.14), 0.5, 0.6)
	for sd in [-0.8, 0.8]:
		var zz: float = dz + sd
		m._mb(Vector3(x0 - 0.6, LAB + 0.95, zz), Vector3(1.2, 0.04, 0.04), vas, false, Vector3.ZERO, self)
		m._mb(Vector3(pih_x - 0.75, LAB * 0.55 + 0.95, zz), Vector3(1.6, 0.04, 0.04), vas, false, Vector3(0, 0, -rad_to_deg(atan2(LAB * 0.85, 1.5))), self)
		for px in [x0 - 0.05, pih_x, pih_x - 1.5]:
			var base_y: float = LAB if px >= pih_x - 0.01 else LAB / 6.0
			m._mb(Vector3(px, base_y + 0.47, zz), Vector3(0.04, 0.95, 0.04), vas, false, Vector3.ZERO, self)
		for k in range(1, 6):
			var px2 := x0 - 0.2 * k
			m._mb(Vector3(px2, LAB + 0.47, zz), Vector3(0.018, 0.95, 0.018), vas, false, Vector3.ZERO, self)
	# előtető
	m._mb(Vector3(x0 - 0.7, LAB + 2.55, dz), Vector3(1.4, 0.1, 2.0), beton, false, Vector3.ZERO, self)
	# sátortető, ereszcsatorna, kémény, antenna
	_satorteto(x0 - 0.6, x1 + 0.6, z0 - 0.6, z1 + 0.6, eresz, 2.9)
	var bad := _szin(Color(0.55, 0.57, 0.58), 0.4, 0.8)
	for e in [["x", z0 - 0.62], ["x", z1 + 0.62], ["z", x0 - 0.62], ["z", x1 + 0.62]]:
		if e[0] == "x":
			m._mb(Vector3(cx, eresz - 0.08, e[1]), Vector3(x1 - x0 + 1.3, 0.12, 0.12), bad, false, Vector3.ZERO, self)
		else:
			m._mb(Vector3(e[1], eresz - 0.08, cz), Vector3(0.12, 0.12, z1 - z0 + 1.3), bad, false, Vector3.ZERO, self)
	for c in [Vector2(x0 - 0.55, z0 - 0.55), Vector2(x1 + 0.55, z0 - 0.55), Vector2(x1 + 0.55, z1 + 0.55), Vector2(x0 - 0.55, z1 + 0.55)]:
		var w := Vector2(x0 - 0.1 if c.x < cx else x1 + 0.1, z0 - 0.1 if c.y < cz else z1 + 0.1)
		m._mc(Vector3(w.x, eresz / 2.0, w.y), 0.05, 0.05, eresz, bad, false, Vector3.ZERO, self, 8)
	var tegla := _anyag("tegla", _tex("tegla"), Color(1, 1, 1), 1.6, 0.9)
	m._mb(Vector3(52.2, 5.6, 4.0), Vector3(0.6, 3.6, 0.6), tegla, false, Vector3.ZERO, self)
	m._mb(Vector3(52.2, 7.45, 4.0), Vector3(0.72, 0.1, 0.72), beton, false, Vector3.ZERO, self)
	m._mc(Vector3(52.2, 8.6, 4.0), 0.02, 0.02, 2.2, bad, false, Vector3.ZERO, self, 6)
	for k in range(4):
		var w := 1.2 - k * 0.18
		m._mb(Vector3(52.2, 8.9 + k * 0.22, 4.0), Vector3(0.015, 0.015, w), bad, false, Vector3.ZERO, self)
	m._mb(Vector3(52.2, 8.9, 4.0), Vector3(0.015, 0.015, 0.015), bad, false, Vector3.ZERO, self)
	m._mc(Vector3(52.2, 8.9 + 0.33, 4.0), 0.012, 0.012, 1.3, bad, false, Vector3(90, 0, 0), self, 6)

	# drótkerítés betonoszlopokkal, nyugaton kocsibeálló kapu és kiskapu
	var tx0: float = SZ_TELEK[0]
	var tx1: float = SZ_TELEK[1]
	var tz0: float = SZ_TELEK[2]
	var tz1: float = SZ_TELEK[3]
	_drotkerites("x", tz0, tx0, tx1)
	_drotkerites("x", tz1, tx0, tx1)
	_drotkerites("z", tx1, tz0, tz1)
	_drotkerites("z", tx0, tz0, 14.8)
	_drotkerites("z", tx0, 18.9, 19.9)
	_drotkerites("z", tx0, 21.0, tz1)
	# kétszárnyú vaskapu (csukva) és kiskapu
	_vaskapu(tx0, 14.8, 18.9)
	_vaskapu(tx0, 19.9, 21.0)
	# postaláda, házszám
	m._mb(Vector3(tx0 - 0.05, 0.6, 21.3), Vector3(0.06, 1.2, 0.06), vas, false, Vector3.ZERO, self)
	m._mb(Vector3(tx0 - 0.12, 1.25, 21.3), Vector3(0.18, 0.3, 0.36), _szin(Color(0.15, 0.32, 0.18), 0.5, 0.3), false, Vector3.ZERO, self)
	var hsz := Label3D.new()
	hsz.text = "12"
	hsz.font_size = 48
	hsz.pixel_size = 0.004
	hsz.modulate = Color(0.95, 0.95, 0.9)
	hsz.outline_modulate = Color(0.1, 0.2, 0.5)
	hsz.outline_size = 22
	hsz.position = Vector3(x0 - 0.02, LAB + 2.3, 6.9)
	hsz.rotation.y = -PI / 2.0
	add_child(hsz)
	# beállló (kavics) és járólapos járda a lépcsőig
	var kavics := _anyag("sz_kavics", m._tex("kavics"), Color(0.6, 0.57, 0.5), 1.2, 0.95)
	m._mb(Vector3(40.6, 0.012, 16.85), Vector3(7.2, 0.02, 4.0), kavics, false, Vector3.ZERO, self)
	var lap := _anyag("jarolap", m._tex("ko"), Color(0.8, 0.79, 0.76), 1.2, 0.9)
	m._mb(Vector3(40.8, 0.015, 20.45), Vector3(7.6, 0.025, 1.0), lap, false, Vector3.ZERO, self)
	m._mb(Vector3(42.0, 0.016, 14.0), Vector3(1.0, 0.025, 12.0), lap, false, Vector3.ZERO, self)
	# kert: fák, bokrok, veteményes, ruhaszárító
	var fak := [["dio", Vector3(59.5, 0, 20.5)], ["alma", Vector3(58.5, 0, -2.5)], ["szilva", Vector3(40.5, 0, -2.0)],
		["feny", Vector3(61.0, 0, 8.0)], ["korte", Vector3(49.0, 0, 22.5)], ["alma", Vector3(53.5, 0, 17.0)]]
	for i in range(fak.size()):
		_fa(fak[i][1], fak[i][0], 1.0, 8100 + i)
	var bokrok := [[Vector3(44.2, 0, 12.6), 0.55, Color(0.9, 0.4, 0.7)], [Vector3(44.2, 0, 0.6), 0.6, Color(0, 0, 0, 0)],
		[Vector3(38.2, 0, 24.8), 0.7, Color(0.95, 0.95, 0.95)], [Vector3(38.2, 0, -4.8), 0.6, Color(0, 0, 0, 0)],
		[Vector3(56.5, 0, 11.8), 0.5, Color(0.95, 0.85, 0.3)]]
	for i in range(bokrok.size()):
		var before := m.get_child_count()
		m._bush2(bokrok[i][0], bokrok[i][1], bokrok[i][2], 8200 + i)
		_athelyez(before)
	var before2 := m.get_child_count()
	m._veg_garden(55.5, 61.5, -4.5, 3.5)
	m._clothesline(Vector3(57.0, 0, 9.5), 5.0)
	_athelyez(before2)

func _ablak(axis: String, sik: float, kifele: float, kozep: float, w: float, h: float, y0: float, szulo: Node3D = null) -> void:
	var host: Node3D = szulo if szulo != null else self
	# axis "x": a fal a z = sik síkban, az ablak x mentén; "z": a fal az x = sik síkban
	var keret := _szin(Color(0.96, 0.96, 0.94), 0.45)
	var uveg := _szin(Color(0.16, 0.22, 0.26), 0.08, 0.5)
	var parkany := _anyag("beton", m._tex("kavics"), Color(0.72, 0.71, 0.68), 0.9, 0.9)
	var redony := _anyag("redony", _tex("redony"), Color(0.55, 0.36, 0.2), 3.0, 0.7)
	var yc := y0 + h / 2.0
	var parts := [
		[0.0, yc, w - 0.1, h - 0.1, 0.012, uveg],                 # üveg (kissé beljebb)
		[0.0, y0 + h - 0.04, w, 0.08, 0.05, keret],               # felső keret
		[0.0, y0 + 0.04, w, 0.08, 0.05, keret],                   # alsó keret
		[-w / 2.0 + 0.04, yc, 0.08, h, 0.05, keret],              # oldalak
		[w / 2.0 - 0.04, yc, 0.08, h, 0.05, keret],
		[0.0, yc, 0.07, h, 0.05, keret],                          # középosztó
		[0.0, y0 - 0.04, w + 0.12, 0.06, 0.16, parkany],          # könyöklő
		[0.0, y0 + h + 0.13, w + 0.08, 0.22, 0.12, redony],       # redőnytok
		[0.0, y0 + h - 0.22, w - 0.04, 0.4, 0.035, redony],       # félig leengedett redőny
	]
	if w < 1.0:
		parts.remove_at(5)
	for p in parts:
		var along: float = p[0]
		var y: float = p[1]
		var pw: float = p[2]
		var ph: float = p[3]
		var dep: float = p[4]
		var off := sik + kifele * dep / 2.0
		if axis == "x":
			m._mb(Vector3(kozep + along, y, off), Vector3(pw, ph, dep), p[5], false, Vector3.ZERO, host)
		else:
			m._mb(Vector3(off, y, kozep + along), Vector3(dep, ph, pw), p[5], false, Vector3.ZERO, host)

# sátortető (négy háromszög, a cserép a lejtő irányában fut), alatta világos eresz-deszkázat
func _satorteto(x0: float, x1: float, z0: float, z1: float, y: float, h: float, szulo: Node3D = null, tetomat: Material = null) -> void:
	var host: Node3D = szulo if szulo != null else self
	var c := Vector3((x0 + x1) / 2.0, y + h, (z0 + z1) / 2.0)
	var sarkok := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	var st := _uj_st()
	for i in range(4):
		var a: Vector3 = sarkok[i]
		var b: Vector3 = sarkok[(i + 1) % 4]
		var L := a.distance_to(b)
		var mid := (a + b) / 2.0
		var slant := mid.distance_to(c)
		var nrm := (b - a).cross(c - a).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		for v in [[a, Vector2(0, slant)], [b, Vector2(L, slant)], [c, Vector2(L / 2.0, 0)]]:
			st.set_normal(nrm)
			st.set_uv(v[1] * 0.45)
			st.add_vertex(v[0])
	var mat: Material = tetomat if tetomat != null else _anyag("cserep", _tex("cserep"), Color(1, 1, 1), 1.0, 0.85, false)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	host.add_child(mi)
	# éllécek (gerinccserép) a sarkokból a csúcsig
	var gerinc := _szin(Color(0.55, 0.22, 0.13), 0.8) if tetomat == null else mat
	for a in sarkok:
		_lec(host, a + Vector3(0, 0.04, 0), c + Vector3(0, 0.04, 0), 0.16, 0.1, gerinc)
	# eresz alja
	m._mb(Vector3(c.x, y - 0.02, c.z), Vector3(x1 - x0, 0.03, z1 - z0), _szin(Color(0.85, 0.82, 0.75), 0.9), false, Vector3.ZERO, host)

# léc / gerenda két pont között (helyi koordinátában)
func _lec(host: Node3D, a: Vector3, b: Vector3, w: float, h: float, mat: Material) -> MeshInstance3D:
	var d := b - a
	var o := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, d.length())
	o.mesh = bm
	o.material_override = mat
	var up := Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT
	o.transform = Transform3D(Basis.looking_at(d, up), (a + b) / 2.0)
	host.add_child(o)
	return o

func _drotkerites(axis: String, fixed: float, a0: float, a1: float) -> void:
	var L := a1 - a0
	if L <= 0.05:
		return
	var oszlop := _anyag("beton", m._tex("kavics"), Color(0.72, 0.71, 0.68), 0.9, 0.9)
	var drot: StandardMaterial3D
	if _mat_cache.has("drot"):
		drot = _mat_cache["drot"]
	else:
		drot = _anyag("drot", _tex("drot"), Color(0.32, 0.45, 0.34), 3.0, 0.5)
		drot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		drot.alpha_scissor_threshold = 0.5
		drot.metallic = 0.5
	var n := maxi(1, int(ceil(L / 2.5)))
	for i in range(n + 1):
		var t := a0 + L * float(i) / n
		var p := Vector3(t, 0.75, fixed) if axis == "x" else Vector3(fixed, 0.75, t)
		m._mb(p, Vector3(0.1, 1.5, 0.1), oszlop, true, Vector3.ZERO, self)
	var c := (a0 + a1) / 2.0
	var panel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(L, 1.35, 0.004) if axis == "x" else Vector3(0.004, 1.35, L)
	panel.mesh = bm
	panel.material_override = drot
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.position = Vector3(c, 0.75, fixed) if axis == "x" else Vector3(fixed, 0.75, c)
	add_child(panel)
	# feszítődrót fent és lent + láthatatlan ütköző
	var vas := _szin(Color(0.3, 0.33, 0.3), 0.5, 0.7)
	for y in [0.1, 1.42]:
		if axis == "x":
			m._mb(Vector3(c, y, fixed), Vector3(L, 0.012, 0.012), vas, false, Vector3.ZERO, self)
		else:
			m._mb(Vector3(fixed, y, c), Vector3(0.012, 0.012, L), vas, false, Vector3.ZERO, self)
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(L, 1.5, 0.06) if axis == "x" else Vector3(0.06, 1.5, L)
	cs.shape = bs
	b.position = Vector3(c, 0.75, fixed) if axis == "x" else Vector3(fixed, 0.75, c)
	b.add_child(cs)
	add_child(b)

# zöldre festett vaskapu (csukva), a nyugati kerítés síkjában z0..z1 között
func _vaskapu(x: float, z0: float, z1: float) -> void:
	var zold := _szin(Color(0.16, 0.33, 0.2), 0.5, 0.4)
	var drot: StandardMaterial3D = _mat_cache.get("drot")
	var szarny := 2 if z1 - z0 > 2.0 else 1
	var w := (z1 - z0) / szarny
	for k in range(szarny):
		var a := z0 + w * k + 0.04
		var b := z0 + w * (k + 1) - 0.04
		var c := (a + b) / 2.0
		for y in [0.12, 1.38]:
			m._mb(Vector3(x, y, c), Vector3(0.04, 0.04, b - a), zold, false, Vector3.ZERO, self)
		for zz in [a + 0.02, b - 0.02]:
			m._mb(Vector3(x, 0.75, zz), Vector3(0.04, 1.3, 0.04), zold, false, Vector3.ZERO, self)
		var p := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.004, 1.22, b - a - 0.06)
		p.mesh = bm
		p.material_override = drot
		p.position = Vector3(x, 0.75, c)
		add_child(p)
	m._mb(Vector3(x, 0.8, z0), Vector3(0.1, 1.6, 0.1), zold, true, Vector3.ZERO, self)
	m._mb(Vector3(x, 0.8, z1), Vector3(0.1, 1.6, 0.1), zold, true, Vector3.ZERO, self)
	m._mb(Vector3(x - 0.06, 0.7, (z0 + z1) / 2.0 + (0.1 if szarny == 2 else w / 2.0 - 0.15)), Vector3(0.04, 0.03, 0.12), _szin(Color(0.2, 0.2, 0.2), 0.5, 0.8), false, Vector3.ZERO, self)
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.06, 1.4, z1 - z0)
	cs.shape = bs
	b.position = Vector3(x, 0.7, (z0 + z1) / 2.0)
	b.add_child(cs)
	add_child(b)

# =====================================================================
#  Táj: fenyves erdősáv a pálya északi szélén, távoli dombok (Balaton-felvidék)
# =====================================================================

func _tajkep() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3131
	# erdősáv z -425..-470 között (a láthatatlan fal mögött), ritkább fenyő + nyír
	var x := -640.0
	while x < 1040.0:
		for k in range(2):
			for zz in [-432.0 - k * 14.0, 492.0 + k * 14.0]:
				var p := Vector3(x + r.randf_range(-6, 6), 0, zz + r.randf_range(-5, 5))
				if szabad(p.x, p.z, 2.0):
					_fa(p, "feny" if r.randf() < 0.7 else "nyir", r.randf_range(1.5, 2.3), 20000 + int(x) * 3 + k + int(zz))
		x += r.randf_range(9.0, 15.0)
	# erdősáv a keleti és a nyugati szélen is
	var z := -420.0
	while z < 480.0:
		for xx in [1002.0, -612.0]:
			var p := Vector3(xx + r.randf_range(-5, 5), 0, z)
			if szabad(p.x, p.z, 2.0):
				_fa(p, "feny" if r.randf() < 0.6 else ("dio" if xx > 0.0 else "nyir"), r.randf_range(1.4, 2.1), 21000 + int(z) + int(xx))
		z += r.randf_range(10.0, 16.0)
	# a fák látótávolsága itt nagyobb (a pálya széle messziről is látsszon)
	for n in _fak.get_children():
		_lathatosag(n, 900.0)
	# távoli, erdős dombok északon (Balaton-felvidék) és délen
	var domb := _anyag("domb", m._tex("lomb"), Color(0.3, 0.42, 0.25), 0.02, 0.95)
	for i in range(9):
		var dx := -900.0 + i * 260.0 + r.randf_range(-60, 60)
		var hh := r.randf_range(45.0, 110.0)
		m._ms(Vector3(dx, -hh * 0.25, -1350.0 - r.randf_range(0, 300)), Vector3(r.randf_range(220, 380), hh, r.randf_range(160, 260)), domb, self)
	for i in range(8):
		var dx := -800.0 + i * 280.0 + r.randf_range(-60, 60)
		var hh := r.randf_range(30.0, 70.0)
		m._ms(Vector3(dx, -hh * 0.25, 1400.0 + r.randf_range(0, 300)), Vector3(r.randf_range(240, 400), hh, r.randf_range(160, 260)), domb, self)

# =====================================================================
#  Domborzat: a Balaton medre a partvonal-sokszögből (előjeles távolság a rácspontokon)
# =====================================================================

func _sdf_szamol() -> void:
	var nx := GNX + 1
	var nz := GNZ + 1
	var poly := _to_poly
	var n := poly.size()
	var bent := PackedByteArray()
	bent.resize(nx * nz)
	for j in range(nz):
		var z := GZ0 + j * GL
		var xs: Array[float] = []
		for k in range(n):
			var a := poly[k]
			var b := poly[(k + 1) % n]
			if (a.y <= z) != (b.y <= z):
				xs.append(a.x + (z - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var i0 := maxi(0, int(ceil((xs[k] - GX0) / GL)))
			var i1 := mini(nx - 1, int(floor((xs[k + 1] - GX0) / GL)))
			for i in range(i0, i1 + 1):
				bent[j * nx + i] = 1
	const SAV := 32.0
	var dist := PackedFloat32Array()
	dist.resize(nx * nz)
	dist.fill(SAV)
	for k in range(n):
		var a := poly[k]
		var b := poly[(k + 1) % n]
		var ab := b - a
		var l2 := maxf(ab.length_squared(), 1e-6)
		var i0 := maxi(0, int(floor((minf(a.x, b.x) - SAV - GX0) / GL)))
		var i1 := mini(nx - 1, int(ceil((maxf(a.x, b.x) + SAV - GX0) / GL)))
		var j0 := maxi(0, int(floor((minf(a.y, b.y) - SAV - GZ0) / GL)))
		var j1 := mini(nz - 1, int(ceil((maxf(a.y, b.y) + SAV - GZ0) / GL)))
		for j in range(j0, j1 + 1):
			var z := GZ0 + j * GL
			var row := j * nx
			for i in range(i0, i1 + 1):
				var q := Vector2(GX0 + i * GL, z)
				var t := clampf((q - a).dot(ab) / l2, 0.0, 1.0)
				var d := q.distance_to(a + ab * t)
				if d < dist[row + i]:
					dist[row + i] = d
	_sdf.resize(nx * nz)
	for k in range(nx * nz):
		_sdf[k] = dist[k] if bent[k] == 1 else -dist[k]

static func _magassag(s: float) -> float:
	if s <= 0.0:
		var t := clampf(1.0 + s / 9.0, 0.0, 1.0)
		return -0.45 * t * t
	return -0.45 - 2.6 * smoothstep(0.0, 30.0, s)

const TEREP_SHADER := """
shader_type spatial;
uniform sampler2D fu : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D homok : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 fu_tint : source_color;
uniform vec4 homok_tint : source_color;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 g = texture(fu, wpos.xz * 0.22).rgb * fu_tint.rgb;
	vec3 h = texture(homok, wpos.xz * 0.6).rgb * homok_tint.rgb;
	float nedves = 1.0 - 0.35 * smoothstep(-0.30, -0.45, wpos.y);
	ALBEDO = mix(h * nedves, g, COLOR.r);
	ROUGHNESS = 0.95;
}
"""

func terep_anyag() -> ShaderMaterial:
	if _mat_cache.has("terep"):
		return _mat_cache["terep"]
	var sh := Shader.new()
	sh.code = TEREP_SHADER
	var mt := ShaderMaterial.new()
	mt.shader = sh
	mt.set_shader_parameter("fu", m._tex("fu"))
	mt.set_shader_parameter("homok", m._tex("kavics"))
	mt.set_shader_parameter("fu_tint", Color(0.29, 0.43, 0.18))
	mt.set_shader_parameter("homok_tint", Color(0.85, 0.78, 0.55))
	_mat_cache["terep"] = mt
	return mt

# a talaj: a rács a tóval (ütközővel), körülötte sík füves dobozok a látóhatárig
func terep_epit(lyuk_x0: float, lyuk_x1: float, lyuk_z0: float, lyuk_z1: float) -> void:
	var nx := GNX + 1
	var nz := GNZ + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	cols.resize(nx * nz)
	var h := PackedFloat32Array()
	h.resize(nx * nz)
	for k in range(nx * nz):
		h[k] = _magassag(_sdf[k])
	for j in range(nz):
		for i in range(nx):
			var k := j * nx + i
			verts[k] = Vector3(GX0 + i * GL, h[k], GZ0 + j * GL)
			var hl := h[k - 1] if i > 0 else h[k]
			var hr := h[k + 1] if i < nx - 1 else h[k]
			var hd := h[k - nx] if j > 0 else h[k]
			var hu := h[k + nx] if j < nz - 1 else h[k]
			norms[k] = Vector3(hl - hr, 2.0 * GL, hd - hu).normalized()
			var fu := 1.0 - smoothstep(-7.5, -4.0, _sdf[k])
			cols[k] = Color(fu, fu, fu)
	var idx := PackedInt32Array()
	for j in range(nz - 1):
		var z := GZ0 + j * GL
		for i in range(nx - 1):
			var x := GX0 + i * GL
			if x + GL > lyuk_x0 and x < lyuk_x1 and z + GL > lyuk_z0 and z < lyuk_z1:
				continue
			var a := j * nx + i
			idx.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Terep"
	mi.mesh = mesh
	mi.material_override = terep_anyag()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var b := StaticBody3D.new()
	b.name = "TerepTest"
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	b.add_child(cs)
	b.add_child(mi)
	m.add_child(b)
	# a rácson kívül: sík talaj (doboz, teteje y = 0)
	var gx1 := GX0 + GNX * GL
	var gz1 := GZ0 + GNZ * GL
	const K := 4000.0
	for r in [[-K, GX0, -K, K], [gx1, K, -K, K], [GX0, gx1, -K, GZ0], [GX0, gx1, gz1, K]]:
		var mb := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(r[1] - r[0], 1.0, r[3] - r[2])
		mb.mesh = bm
		mb.material_override = terep_anyag()
		mb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sb := StaticBody3D.new()
		sb.position = Vector3((r[0] + r[1]) / 2.0, -0.5, (r[2] + r[3]) / 2.0)
		var cs2 := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs2.shape = bs
		sb.add_child(cs2)
		sb.add_child(mb)
		m.add_child(sb)

# a víz: csak a tó cellái fölött (a garázs aknájába nem lóg be)
func viz_epit(mat: Material) -> void:
	var nx := GNX + 1
	var st := _uj_st()
	for j in range(GNZ):
		for i in range(GNX):
			var k := j * nx + i
			if _sdf[k] < -10.0 and _sdf[k + 1] < -10.0 and _sdf[k + nx] < -10.0 and _sdf[k + nx + 1] < -10.0:
				continue
			var x := GX0 + i * GL
			var z := GZ0 + j * GL
			var mn := minf(minf(_magassag(_sdf[k]), _magassag(_sdf[k + 1])), minf(_magassag(_sdf[k + nx]), _magassag(_sdf[k + nx + 1])))
			if mn > VIZ_Y - 0.01:
				continue
			var A := Vector3(x, VIZ_Y, z)
			var B := Vector3(x + GL, VIZ_Y, z)
			var C := Vector3(x, VIZ_Y, z + GL)
			var D := Vector3(x + GL, VIZ_Y, z + GL)
			for v in [A, B, C, B, D, C]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Balaton"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(mi)
