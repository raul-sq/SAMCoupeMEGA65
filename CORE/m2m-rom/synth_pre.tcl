# Se ejecuta antes de la sintesis: regenera la ROM del firmware de M2M (m2m-rom.rom).
# El directorio de trabajo es CORE/CORE-Rx.runs/synth_1/
#
# make_rom.sh es un script de bash. En Linux y macOS se lanza directamente; en Windows
# se lanza a traves de WSL. Si no se puede ejecutar pero ya existe una m2m-rom.rom
# (generada a mano con ./make_rom.sh), se continua con ella y se avisa.

set cur_dir [pwd]
cd ../../../CORE/m2m-rom/

if {$::tcl_platform(platform) eq "windows"} {
   set cmd [list wsl ./make_rom.sh]
} else {
   set cmd [list ./make_rom.sh]
}

if {[catch {exec {*}$cmd 2>@1} result]} {
   if {[file exists m2m-rom.rom]} {
      puts "WARNING: no se pudo ejecutar make_rom.sh ($result)."
      puts "WARNING: se usa la m2m-rom.rom ya existente. Si has cambiado globals.vhd o el"
      puts "WARNING: firmware, ejecuta antes ./make_rom.sh a mano en CORE/m2m-rom."
   } else {
      cd $cur_dir
      error "No se pudo generar m2m-rom.rom: $result"
   }
} else {
   puts $result
}

cd $cur_dir
