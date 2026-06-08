`include "environment.sv"

module test(inf in);
    environment env;
    initial begin
        env = new(in);
        env.run();
        $display("[TEST] Simulation complete.");
      //  $finish;
    end
endmodule
