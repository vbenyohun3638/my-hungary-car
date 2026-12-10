# my-hungary-car mappa rendezése (2026-12-10). Semmit nem töröl: ami már az új helyen van (átírt változat),
# annak régi példánya az archive/eredeti_rendezes_elott/ mappába kerül.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
if (-not (Test-Path "project.godot")) { throw "Nem a projekt gyökerében vagyok: $root" }
$backup = "archive\eredeti_rendezes_elott"
function Mv($from, $to) {
  if (-not (Test-Path -LiteralPath $from)) { Write-Host "nincs meg (kihagyva): $from"; return }
  if (Test-Path -LiteralPath $to) { $to = Join-Path $backup $from }
  $dir = Split-Path -Parent $to
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  Move-Item -LiteralPath $from -Destination $to
  Write-Host "$from -> $to"
}
Mv "auto_0.png" "archive\regi_auto_kepek\auto_0.png"
Mv "auto_0.png.import" "archive\regi_auto_kepek\auto_0.png.import"
Mv "auto_1.png" "archive\regi_auto_kepek\auto_1.png"
Mv "auto_1.png.import" "archive\regi_auto_kepek\auto_1.png.import"
Mv "auto_10.png" "archive\regi_auto_kepek\auto_10.png"
Mv "auto_10.png.import" "archive\regi_auto_kepek\auto_10.png.import"
Mv "auto_11.png" "archive\regi_auto_kepek\auto_11.png"
Mv "auto_11.png.import" "archive\regi_auto_kepek\auto_11.png.import"
Mv "auto_12.png" "archive\regi_auto_kepek\auto_12.png"
Mv "auto_12.png.import" "archive\regi_auto_kepek\auto_12.png.import"
Mv "auto_13.png" "archive\regi_auto_kepek\auto_13.png"
Mv "auto_13.png.import" "archive\regi_auto_kepek\auto_13.png.import"
Mv "auto_14.png" "archive\regi_auto_kepek\auto_14.png"
Mv "auto_14.png.import" "archive\regi_auto_kepek\auto_14.png.import"
Mv "auto_15.png" "archive\regi_auto_kepek\auto_15.png"
Mv "auto_15.png.import" "archive\regi_auto_kepek\auto_15.png.import"
Mv "auto_16.png" "archive\regi_auto_kepek\auto_16.png"
Mv "auto_16.png.import" "archive\regi_auto_kepek\auto_16.png.import"
Mv "auto_17.png" "archive\regi_auto_kepek\auto_17.png"
Mv "auto_17.png.import" "archive\regi_auto_kepek\auto_17.png.import"
Mv "auto_18.png" "archive\regi_auto_kepek\auto_18.png"
Mv "auto_18.png.import" "archive\regi_auto_kepek\auto_18.png.import"
Mv "auto_19.png" "archive\regi_auto_kepek\auto_19.png"
Mv "auto_19.png.import" "archive\regi_auto_kepek\auto_19.png.import"
Mv "auto_2.png" "archive\regi_auto_kepek\auto_2.png"
Mv "auto_2.png.import" "archive\regi_auto_kepek\auto_2.png.import"
Mv "auto_3.png" "archive\regi_auto_kepek\auto_3.png"
Mv "auto_3.png.import" "archive\regi_auto_kepek\auto_3.png.import"
Mv "auto_4.png" "archive\regi_auto_kepek\auto_4.png"
Mv "auto_4.png.import" "archive\regi_auto_kepek\auto_4.png.import"
Mv "auto_5.png" "archive\regi_auto_kepek\auto_5.png"
Mv "auto_5.png.import" "archive\regi_auto_kepek\auto_5.png.import"
Mv "auto_6.png" "archive\regi_auto_kepek\auto_6.png"
Mv "auto_6.png.import" "archive\regi_auto_kepek\auto_6.png.import"
Mv "auto_7.png" "archive\regi_auto_kepek\auto_7.png"
Mv "auto_7.png.import" "archive\regi_auto_kepek\auto_7.png.import"
Mv "auto_8.png" "archive\regi_auto_kepek\auto_8.png"
Mv "auto_8.png.import" "archive\regi_auto_kepek\auto_8.png.import"
Mv "auto_9.png" "archive\regi_auto_kepek\auto_9.png"
Mv "auto_9.png.import" "archive\regi_auto_kepek\auto_9.png.import"
Mv "auto_v5_00_geometro_Ok.png" "models\auto\auto_v5_00_geometro_Ok.png"
Mv "auto_v5_00_geometro_Ok.png.import" "models\auto\auto_v5_00_geometro_Ok.png.import"
Mv "auto_v5_01_geometro_Ok.png" "models\auto\auto_v5_01_geometro_Ok.png"
Mv "auto_v5_01_geometro_Ok.png.import" "models\auto\auto_v5_01_geometro_Ok.png.import"
Mv "auto_v5_02_muszerfal_muanyag.png" "models\auto\auto_v5_02_muszerfal_muanyag.png"
Mv "auto_v5_02_muszerfal_muanyag.png.import" "models\auto\auto_v5_02_muszerfal_muanyag.png.import"
Mv "auto_v5_03_szovet_ajto.png" "models\auto\auto_v5_03_szovet_ajto.png"
Mv "auto_v5_03_szovet_ajto.png.import" "models\auto\auto_v5_03_szovet_ajto.png.import"
Mv "auto_v5_04_muszerfal_sotet.png" "models\auto\auto_v5_04_muszerfal_sotet.png"
Mv "auto_v5_04_muszerfal_sotet.png.import" "models\auto\auto_v5_04_muszerfal_sotet.png.import"
Mv "auto_v5_05_szellozo.png" "models\auto\auto_v5_05_szellozo.png"
Mv "auto_v5_05_szellozo.png.import" "models\auto\auto_v5_05_szellozo.png.import"
Mv "auto_v5_06_futes_panel.png" "models\auto\auto_v5_06_futes_panel.png"
Mv "auto_v5_06_futes_panel.png.import" "models\auto\auto_v5_06_futes_panel.png.import"
Mv "auto_v5_07_radio.png" "models\auto\auto_v5_07_radio.png"
Mv "auto_v5_07_radio.png.import" "models\auto\auto_v5_07_radio.png.import"
Mv "auto_v5_08_muszeregyseg.png" "models\auto\auto_v5_08_muszeregyseg.png"
Mv "auto_v5_08_muszeregyseg.png.import" "models\auto\auto_v5_08_muszeregyseg.png.import"
Mv "auto_v5_09_szonyeg.png" "models\auto\auto_v5_09_szonyeg.png"
Mv "auto_v5_09_szonyeg.png.import" "models\auto\auto_v5_09_szonyeg.png.import"
Mv "auto_v5_10_hangszoro.png" "models\auto\auto_v5_10_hangszoro.png"
Mv "auto_v5_10_hangszoro.png.import" "models\auto\auto_v5_10_hangszoro.png.import"
Mv "auto_v5_11_rendszam_elso_mat.png" "models\auto\auto_v5_11_rendszam_elso_mat.png"
Mv "auto_v5_11_rendszam_elso_mat.png.import" "models\auto\auto_v5_11_rendszam_elso_mat.png.import"
Mv "auto_v5_12_rendszam_hatso_mat.png" "models\auto\auto_v5_12_rendszam_hatso_mat.png"
Mv "auto_v5_12_rendszam_hatso_mat.png.import" "models\auto\auto_v5_12_rendszam_hatso_mat.png.import"
Mv "auto_v5_13_emblema_krom.png" "models\auto\auto_v5_13_emblema_krom.png"
Mv "auto_v5_13_emblema_krom.png.import" "models\auto\auto_v5_13_emblema_krom.png.import"
Mv "auto_v5_14_felirat_suzuki.png" "models\auto\auto_v5_14_felirat_suzuki.png"
Mv "auto_v5_14_felirat_suzuki.png.import" "models\auto\auto_v5_14_felirat_suzuki.png.import"
Mv "auto_v5_15_felirat_swift.png" "models\auto\auto_v5_15_felirat_swift.png"
Mv "auto_v5_15_felirat_swift.png.import" "models\auto\auto_v5_15_felirat_swift.png.import"
Mv "auto.glb" "models\auto\auto.glb"
Mv "auto.glb.import" "models\auto\auto.glb.import"
Mv "car_part.gd" "scripts\car_part.gd"
Mv "car_part.gd.uid" "scripts\car_part.gd.uid"
Mv "car_slot.gd" "scripts\car_slot.gd"
Mv "car_slot.gd.uid" "scripts\car_slot.gd.uid"
Mv "door.gd" "scripts\door.gd"
Mv "door.gd.uid" "scripts\door.gd.uid"
Mv "files.zip" "archive\files.zip"
Mv "HANG_TELEPITES.txt" "docs\HANG_TELEPITES.txt"
Mv "KREDITEK.txt" "docs\KREDITEK.txt"
Mv "main.gd" "scripts\main.gd"
Mv "main.gd.uid" "scripts\main.gd.uid"
Mv "player.gd" "scripts\player.gd"
Mv "player.gd.uid" "scripts\player.gd.uid"
Mv "swift_0.png" "models\swift\swift_0.png"
Mv "swift_0.png.import" "models\swift\swift_0.png.import"
Mv "swift_1.png" "models\swift\swift_1.png"
Mv "swift_1.png.import" "models\swift\swift_1.png.import"
Mv "swift_10.png" "models\swift\swift_10.png"
Mv "swift_10.png.import" "models\swift\swift_10.png.import"
Mv "swift_11.png" "models\swift\swift_11.png"
Mv "swift_11.png.import" "models\swift\swift_11.png.import"
Mv "swift_12.png" "models\swift\swift_12.png"
Mv "swift_12.png.import" "models\swift\swift_12.png.import"
Mv "swift_13.png" "models\swift\swift_13.png"
Mv "swift_13.png.import" "models\swift\swift_13.png.import"
Mv "swift_14.png" "models\swift\swift_14.png"
Mv "swift_14.png.import" "models\swift\swift_14.png.import"
Mv "swift_15.png" "models\swift\swift_15.png"
Mv "swift_15.png.import" "models\swift\swift_15.png.import"
Mv "swift_16.png" "models\swift\swift_16.png"
Mv "swift_16.png.import" "models\swift\swift_16.png.import"
Mv "swift_17.png" "models\swift\swift_17.png"
Mv "swift_17.png.import" "models\swift\swift_17.png.import"
Mv "swift_2.png" "models\swift\swift_2.png"
Mv "swift_2.png.import" "models\swift\swift_2.png.import"
Mv "swift_3.png" "models\swift\swift_3.png"
Mv "swift_3.png.import" "models\swift\swift_3.png.import"
Mv "swift_4.png" "models\swift\swift_4.png"
Mv "swift_4.png.import" "models\swift\swift_4.png.import"
Mv "swift_5.png" "models\swift\swift_5.png"
Mv "swift_5.png.import" "models\swift\swift_5.png.import"
Mv "swift_6.png" "models\swift\swift_6.png"
Mv "swift_6.png.import" "models\swift\swift_6.png.import"
Mv "swift_7.png" "models\swift\swift_7.png"
Mv "swift_7.png.import" "models\swift\swift_7.png.import"
Mv "swift_8.png" "models\swift\swift_8.png"
Mv "swift_8.png.import" "models\swift\swift_8.png.import"
Mv "swift_9.png" "models\swift\swift_9.png"
Mv "swift_9.png.import" "models\swift\swift_9.png.import"
Mv "swift_elol.png" "docs\referencia_fotok\swift_elol.png"
Mv "swift_elol.png.import" "docs\referencia_fotok\swift_elol.png.import"
Mv "swift_hatul.png" "docs\referencia_fotok\swift_hatul.png"
Mv "swift_hatul.png.import" "docs\referencia_fotok\swift_hatul.png.import"
Mv "swift_motorter.png" "docs\referencia_fotok\swift_motorter.png"
Mv "swift_motorter.png.import" "docs\referencia_fotok\swift_motorter.png.import"
Mv "swift_utaster.png" "docs\referencia_fotok\swift_utaster.png"
Mv "swift_utaster.png.import" "docs\referencia_fotok\swift_utaster.png.import"
Mv "swift.glb" "models\swift\swift.glb"
Mv "swift.glb.import" "models\swift\swift.glb.import"
Mv "vehicle.gd" "scripts\vehicle.gd"
Mv "vehicle.gd.uid" "scripts\vehicle.gd.uid"
Mv "eszkozok\.gdignore" "tools\.gdignore"
Mv "eszkozok\interior.py" "tools\interior.py"
Mv "eszkozok\swift_generator.py" "tools\swift_generator.py"
if ((Test-Path "eszkozok") -and -not (Get-ChildItem -Force "eszkozok")) { Remove-Item "eszkozok" }  # csak az üres mappát
Write-Host "KESZ"
