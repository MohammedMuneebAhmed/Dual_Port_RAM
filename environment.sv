`include "transaction.sv"
`include "generator.sv"
`include "driver_a.sv"
`include "driver_b.sv"
`include "monitor_a.sv"
`include "monitor_b.sv"
`include "scoreboard.sv"

// ============================================================================
// ENVIRONMENT
// ============================================================================
class environment;

    driver_a    drva;
    driver_b    drvb;
    monitor_a   mona;
    monitor_b   monb;
    generator   gen;
    scoreboard  scb;

    mailbox #(transaction) gen2drva;
    mailbox #(transaction) gen2drvb;
    mailbox #(transaction) mona2scb;
    mailbox #(transaction) monb2scb;

    virtual inf vinf;

    function new(virtual inf vinf);
        this.vinf = vinf;

        gen2drva = new();
        gen2drvb = new();
        mona2scb = new();
        monb2scb = new();

        gen  = new(gen2drva, gen2drvb);
        mona = new(mona2scb, vinf);
        monb = new(monb2scb, vinf);
        scb  = new(mona2scb, monb2scb, vinf);

        drva = new(gen2drva, vinf,
                   generator::WRITE_COUNT,
                   generator::READ_COUNT);
        drvb = new(gen2drvb, vinf,
                   generator::WRITE_COUNT,
                   generator::READ_COUNT);
    endfunction

    task run();
        fork
            gen.run();
            drva.run();
            drvb.run();
            mona.run();
            monb.run();
            scb.run();
        join_none

        @(gen.done);

        // Drain: allow all pending pipeline and scoreboard operations to
        // complete.  Worst case = READ_COUNT cycles on the slower clock.
        // With clkb=14 ns and 106 reads: 106 × 14 = ~1500 ns after last cmd.
        // WRITE_COUNT × 14 ns driver time = ~5200 ns.
        // Total budget is well under tb_top's 11 us timeout.
        repeat(50)
            @(posedge vinf.clkb);

        scb.report();
    endtask

endclass
