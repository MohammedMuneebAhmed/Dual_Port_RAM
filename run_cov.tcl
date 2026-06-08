# Compile RTL + TB with coverage
vlog -sv +cover=bcestf top.sv tb_top.sv

# Start simulation with coverage
vsim -gui -coverage -assertdebug -voptargs=+acc -onfinish stop work.tb_top

# Load waveform script
#do Serial_adder_wave.do

# Run simulation
run -all

#coverage exclude -toggle sim:/tb_top/DUT/i_stream2[3]
#coverage exclude -toggle sim:/topmodule_tb/dut/u2/i_mode
#coverage exclude -toggle sim:/topmodule_tb/dut/u3/i_mode
# Save coverage database
coverage save -assert -directive -cvg -codeAll cov.ucdb

# Generate HTML coverage report
vcover report -html -output covhtmlreport \
    -details -assert -directive -cvg \
    -code bcefst -threshL 50 -threshH 90 cov.ucdb

# (Optional) open report in browser
exec firefox covhtmlreport/index.html &

