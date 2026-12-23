onerror {quit -code 1}
do build.do
vsim -onfinish stop work.check_day
run -all
quit -f
