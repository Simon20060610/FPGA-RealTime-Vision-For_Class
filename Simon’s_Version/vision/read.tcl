package require ::quartus::insystem_source_probe
set hw [lindex [get_hardware_names] 0]
set dev [lindex [get_device_names -hardware_name $hw] 0]
foreach inst [get_insystem_source_probe_instance_info -hardware_name $hw -device_name $dev] {
 if {[lindex $inst 3] eq [lindex $argv 0]} {set idx [lindex $inst 0]}
}
if {![info exists idx]} {error "Wrong bitstream"}
start_insystem_source_probe -hardware_name $hw -device_name $dev
if {$argc>1} {write_source_data -instance_index $idx -value [lindex $argv 1]}
after 200
for {set i 0} {$i<4} {incr i} {
 puts "SAMPLE [read_probe_data -instance_index $idx -value_in_hex]"
 after 370
}
end_insystem_source_probe
