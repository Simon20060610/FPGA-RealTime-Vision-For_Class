do build.do
vsim -voptargs=+acc work.tb
do wave.do
run -all
