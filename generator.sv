// ============================================================================
// GENERATOR — WRITE_COUNT=370  READ_COUNT=106  TOTAL=476 per driver
// ============================================================================
class generator;

    localparam int WRITE_COUNT = 370;
    localparam int READ_COUNT  = 106;

    mailbox #(transaction) gen2drva;
    mailbox #(transaction) gen2drvb;
    event done;

    function new(mailbox #(transaction) a, mailbox #(transaction) b);
        gen2drva = a; gen2drvb = b;
    endfunction

    // Push one directed transaction (no per-tx display — avoids log flood)
    local task send(bit i_ena, i_wea, bit[4:0] i_addra, bit[7:0] i_dina,
                    bit i_enb, i_web, bit[4:0] i_addrb, bit[7:0] i_dinb);
        transaction tr = new();
        tr.ena=i_ena; tr.wea=i_wea; tr.addra=i_addra; tr.dina=i_dina;
        tr.enb=i_enb; tr.web=i_web; tr.addrb=i_addrb; tr.dinb=i_dinb;
        gen2drva.put(tr.copy());
        gen2drvb.put(tr.copy());
    endtask

    task run();
        transaction tr;
        int i;

        // ── WRITE PHASE ──────────────────────────────────────────────────────

        // W1: 4 patterns × 32 addrs [128 tx]
        begin
            automatic bit[7:0] p[4] = '{8'h55,8'hAA,8'h00,8'hFF};
            foreach(p[k])
                for(i=0;i<32;i++)
                    send(1,1,i[4:0],p[k], 1,1,(i[4:0]^5'h10),~p[k]);
        end
        $display("[GEN] W1 done (128 tx)");

        // W2: nibble patterns × 32 addrs [32 tx]
        for(i=0;i<32;i++) begin
            automatic bit[7:0] d = i[0] ? 8'h0F : 8'hF0;
            send(1,1,i[4:0],d, 1,1,(i[4:0]^5'h10),~d);
        end
        $display("[GEN] W2 done (32 tx)");

        // W3: walking-1 × 4 addr pairs [32 tx]
        begin
            automatic bit[4:0] aa[4]='{5'h00,5'h08,5'h10,5'h18};
            automatic bit[4:0] ba[4]='{5'h10,5'h18,5'h00,5'h08};
            for(i=0;i<8;i++)
                foreach(aa[k]) send(1,1,aa[k],8'b1<<i, 1,1,ba[k],8'b1<<i);
        end
        $display("[GEN] W3 done (32 tx)");

        // W4: walking-0 × 4 addr pairs [32 tx]
        begin
            automatic bit[4:0] aa[4]='{5'h01,5'h09,5'h11,5'h19};
            automatic bit[4:0] ba[4]='{5'h11,5'h19,5'h01,5'h09};
            for(i=0;i<8;i++)
                foreach(aa[k]) send(1,1,aa[k],~(8'b1<<i), 1,1,ba[k],~(8'b1<<i));
        end
        $display("[GEN] W4 done (32 tx)");

        // W5A: collision — Port B BLOCKED [8 tx]
        for(i=0;i<8;i++) send(1,1,i[4:0],8'hA5, 1,1,i[4:0],8'h5A);
        // W5B: collision — wea=0, B passes [8 tx]
        for(i=8;i<16;i++) send(1,0,i[4:0],8'hFF, 1,1,i[4:0],8'hC3);
        // W5C: collision — ena=0, B passes [8 tx]
        for(i=16;i<24;i++) send(0,1,i[4:0],8'hFF, 1,1,i[4:0],8'h3C);
        // W5D: both disabled [8 tx]
        for(i=24;i<32;i++) send(0,0,i[4:0],8'hFF, 0,0,i[4:0],8'hFF);
        $display("[GEN] W5A-D done (32 tx)");

        // W6: Port A disabled [8 tx]
        for(i=0;i<8;i++) send(0,1,i[4:0],8'hBE, 1,1,(5'h18|i[2:0]),8'hEF);
        // W7: Port B disabled [8 tx]
        for(i=0;i<8;i++) send(1,1,(5'h08|i[2:0]),8'h42, 0,1,i[4:0],8'hFF);
        $display("[GEN] W6-W7 done (16 tx)");

        // W8a: one per address with random data [32 tx]
        for(i=0;i<32;i++) begin
            tr=new(); if(!tr.randomize()) $fatal(1,"rand failed");
            tr.ena=1; tr.wea=1; tr.addra=i[4:0];
            tr.enb=1; tr.web=1; tr.addrb=5'(31-i);
            gen2drva.put(tr.copy()); gen2drvb.put(tr.copy());
        end
        // W8b: fully random writes [50 tx]
        repeat(50) begin
            tr=new(); if(!tr.randomize()) $fatal(1,"rand failed");
            tr.ena=1; tr.wea=1; tr.enb=1; tr.web=1;
            gen2drva.put(tr.copy()); gen2drvb.put(tr.copy());
        end
        $display("[GEN] W8a-b done (82 tx)");

        // M1: Port A write + Port B read  [8 tx]  → wr_a×rd_b coverage
        for(i=0;i<8;i++) send(1,1,i[4:0],8'hD5, 1,0,(5'h10|i[3:0]),8'h00);
        // M2: Port A read + Port B disabled [8 tx] → rd_a×dis_b coverage
        for(i=0;i<8;i++) send(1,0,i[4:0],8'h00, 0,0,(5'h10|i[3:0]),8'h00);
        $display("[GEN] M1-M2 done (16 tx)  WRITE PHASE COMPLETE");

        // ── READ PHASE ───────────────────────────────────────────────────────

        // R1: full address sweep [32 tx]
        for(i=0;i<32;i++) send(1,0,i[4:0],8'h00, 1,0,5'(31-i),8'h00);
        $display("[GEN] R1 done (32 tx)");

        // R2: cross-port reads [16 tx]
        for(i=0;i<16;i++) send(1,0,(5'h10|i[3:0]),8'h00, 1,0,i[4:0],8'h00);
        $display("[GEN] R2 done (16 tx)");

        // R3: fully random reads [50 tx]
        repeat(50) begin
            tr=new(); if(!tr.randomize()) $fatal(1,"rand failed");
            tr.ena=1; tr.wea=0; tr.enb=1; tr.web=0;
            gen2drva.put(tr.copy()); gen2drvb.put(tr.copy());
        end
        $display("[GEN] R3 done (50 tx)");

        // M3: Port A read + Port B read simultaneously [8 tx] → rd_a×rd_b
        for(i=0;i<8;i++) send(1,0,i[4:0],8'h00, 1,0,(5'h10|i[3:0]),8'h00);
        $display("[GEN] M3 done (8 tx)  READ PHASE COMPLETE");

        -> done;
    endtask

endclass
