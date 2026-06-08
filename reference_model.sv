// ============================================================================
// REFERENCE MODEL
//
// Stores raw 8-bit data per address (ECC is transparent end-to-end).
// 'valid[addr]' distinguishes unwritten locations from locations written
// with 0x00, preventing false FAIL reports on reads of never-written addrs.
//
// Semaphore protects shared mem[] / valid[] from concurrent scoreboard
// threads (check_loop_a and check_loop_b run in parallel).
// ============================================================================
class reference_model;

    localparam ADDR_W = 5;
    localparam DATA_W = 8;
    localparam DEPTH  = 1 << ADDR_W;   // 32

    bit [DATA_W-1:0] mem   [0:DEPTH-1];
    bit              valid [0:DEPTH-1];

    semaphore sem;

    function new();
        sem = new(1);
        foreach (mem[i]) begin
            mem[i]   = '0;
            valid[i] = 0;
        end
    endfunction

    // -------------------------------------------------------------------------
    // predict_write  — called when scoreboard confirms write is committed in DUT
    // -------------------------------------------------------------------------
    task predict_write(
        input [ADDR_W-1:0] addr,
        input [DATA_W-1:0] data
    );
        sem.get(1);
        mem[addr]   = data;
        valid[addr] = 1;
        sem.put(1);
    endtask

    // -------------------------------------------------------------------------
    // predict_read  — called to get expected output for a completed read
    // -------------------------------------------------------------------------
    task predict_read(
        input  [ADDR_W-1:0] addr,
        output [DATA_W-1:0] data,
        output bit          v
    );
        sem.get(1);
        data = mem[addr];
        v    = valid[addr];
        sem.put(1);
    endtask

endclass
