`include "reference_model.sv"

// ============================================================================
// SCOREBOARD — STRUCT-BASED CYCLE TRACKING + FUNCTIONAL COVERGROUPS
//
// STRUCT: scb_entry_t
//   is_write     : 1=write 0=read
//   addr         : full 5-bit address
//   data         : dina/dinb (writes)
//   issued_cycle : cycle counter when DUT latched command
//   b_blocked    : Port-B collision flag (set at entry time in receive_b)
//   op_a_at_b    : snapshot of Port A operation at Port B's posedge
//                  (used by functional covergroup cross)
//
// DETAILED REPORT COUNTERS (explains why pass_count can exceed read_count):
//   write_commit_a  — Port A writes committed to refm
//   write_commit_b  — Port B writes committed to refm (not blocked)
//   write_block_b   — Port B writes suppressed by collision
//   read_pass_a     — Port A reads that matched expected
//   read_pass_b     — Port B reads that matched expected
//   read_fail_a     — Port A reads that mismatched
//   read_fail_b     — Port B reads that mismatched
//   read_skip_a     — Port A reads of never-written addresses (not checked)
//   read_skip_b     — Port B reads of never-written addresses (not checked)
//
// FUNCTIONAL COVERGROUPS:
//   cg_port_a      — individual Port A operations (write/read/disabled)
//   cg_port_b      — individual Port B operations (write/read/disabled)
//   cg_addr_a      — every address accessed by Port A
//   cg_addr_b      — every address accessed by Port B
//   cg_data_a      — data written by Port A (zero/all-ones/other)
//   cg_data_b      — data written by Port B (zero/all-ones/other)
//   cg_cross_op    — cross of Port A op × Port B op (9 bins)
//   cg_collision   — collision scenarios (blocked / A-read / A-disabled)
//   cg_bank_a      — all 4 banks accessed by Port A
//   cg_bank_b      — all 4 banks accessed by Port B
// ============================================================================

class scoreboard;

    // =========================================================================
    // STRUCT
    // =========================================================================
    typedef struct {
        bit       is_write;
        bit [4:0] addr;
        bit [7:0] data;
        longint   issued_cycle;
        bit       b_blocked;
        // snapshot of Port A operation sampled at Port B's posedge
        // (used by cg_cross_op to determine simultaneous A/B operation)
        bit       snap_ena;
        bit       snap_wea;
    } scb_entry_t;

    // =========================================================================
    // MAILBOXES + VIRTUAL INTERFACE
    // =========================================================================
    mailbox #(transaction) mona2scb;
    mailbox #(transaction) monb2scb;
    virtual inf            vinf;

    // =========================================================================
    // REFERENCE MODEL
    // =========================================================================
    reference_model refm;

    // =========================================================================
    // CYCLE COUNTERS
    // =========================================================================
    longint cycle_a;
    longint cycle_b;

    // =========================================================================
    // PENDING QUEUES + SEMAPHORES
    // =========================================================================
    scb_entry_t pending_a[$];
    scb_entry_t pending_b[$];
    semaphore   qa_sem;
    semaphore   qb_sem;

    // =========================================================================
    // DETAILED COUNTERS
    // =========================================================================
    int write_commit_a;   // Port A write committed to refm
    int write_commit_b;   // Port B write committed to refm
    int write_block_b;    // Port B write suppressed by collision
    int read_pass_a;      // Port A read matched
    int read_pass_b;      // Port B read matched
    int read_fail_a;      // Port A read mismatch
    int read_fail_b;      // Port B read mismatch
    int read_skip_a;      // Port A read of unwritten addr (skipped)
    int read_skip_b;      // Port B read of unwritten addr (skipped)

    // Convenience accessors used in report
    function int pass_count(); return read_pass_a + read_pass_b; endfunction
    function int fail_count(); return read_fail_a + read_fail_b; endfunction

    // =========================================================================
    // ── FUNCTIONAL COVERGROUPS ───────────────────────────────────────────────
    //
    // All covergroups are declared as class members and sampled explicitly
    // (no @event syntax) so they can be called from class tasks without
    // requiring an interface event trigger.
    // =========================================================================

    // -------------------------------------------------------------------------
    // CG_PORT_A : Port A individual operation coverage
    // -------------------------------------------------------------------------
    covergroup cg_port_a;
        cp_op_a : coverpoint op_sample_a {
            bins write_a    = {2'b10};   // ena=1 wea=1
            bins read_a     = {2'b11};   // ena=1 wea=0  (enc: {ena,~wea})
            bins disabled_a = {2'b00};   // ena=0
        }
    endgroup

    // -------------------------------------------------------------------------
    // CG_PORT_B : Port B individual operation coverage
    // -------------------------------------------------------------------------
    covergroup cg_port_b;
        cp_op_b : coverpoint op_sample_b {
            bins write_b    = {2'b10};
            bins read_b     = {2'b11};
            bins disabled_b = {2'b00};
        }
    endgroup

    // -------------------------------------------------------------------------
    // CG_ADDR_A : every address accessed on Port A
    // -------------------------------------------------------------------------
    covergroup cg_addr_a;
        cp_addr_a : coverpoint addr_sample_a {
            bins addr[] = {[0:31]};
        }
    endgroup

    // -------------------------------------------------------------------------
    // CG_ADDR_B : every address accessed on Port B
    // -------------------------------------------------------------------------
    covergroup cg_addr_b;
        cp_addr_b : coverpoint addr_sample_b {
            bins addr[] = {[0:31]};
        }
    endgroup

    // -------------------------------------------------------------------------
    // CG_DATA_A : data value categories written on Port A
    // -------------------------------------------------------------------------
    covergroup cg_data_a;
        cp_data_a : coverpoint data_sample_a {
            bins zero     = {8'h00};
            bins all_ones = {8'hFF};
            bins other    = default;
        }
    endgroup

    // -------------------------------------------------------------------------
    // CG_DATA_B : data value categories written on Port B
    // -------------------------------------------------------------------------
    covergroup cg_data_b;
        cp_data_b : coverpoint data_sample_b {
            bins zero     = {8'h00};
            bins all_ones = {8'hFF};
            bins other    = default;
        }
    endgroup

    // -------------------------------------------------------------------------
    // CG_CROSS_OP : cross of Port A op × Port B op (9 bins)
    //   Sampled when Port B monitor delivers a transaction so both
    //   op_sample_b (from Port B) and op_sample_a (snapshot taken at that
    //   same posedge clkb) are available simultaneously.
    // -------------------------------------------------------------------------
    covergroup cg_cross_op;
        cp_a : coverpoint op_sample_a {
            bins write_a    = {2'b10};
            bins read_a     = {2'b11};
            bins disabled_a = {2'b00};
        }
        cp_b : coverpoint op_sample_b {
            bins write_b    = {2'b10};
            bins read_b     = {2'b11};
            bins disabled_b = {2'b00};
        }
        cx_a_b : cross cp_a, cp_b;
    endgroup

    // -------------------------------------------------------------------------
    // CG_COLLISION : write collision scenarios
    //   blocked   — Port B write suppressed (A wins)
    //   a_reading — same addr, Port A reading (B passes)
    //   a_disabled— same addr, Port A disabled (B passes)
    // -------------------------------------------------------------------------
    covergroup cg_collision;
        cp_coll : coverpoint coll_sample {
            bins no_collision = {3'b000};   // normal — different address
            bins blocked      = {3'b100};   // same addr, A write → B blocked
            bins a_reading    = {3'b010};   // same addr, A read  → B passes
            bins a_disabled   = {3'b001};   // same addr, A dis   → B passes
        }
    endgroup

    // -------------------------------------------------------------------------
    // CG_BANK_A / CG_BANK_B : all 4 banks accessed
    // -------------------------------------------------------------------------
    covergroup cg_bank_a;
        cp_bank_a : coverpoint addr_sample_a[4:3] {
            bins bank[] = {[0:3]};
        }
    endgroup

    covergroup cg_bank_b;
        cp_bank_b : coverpoint addr_sample_b[4:3] {
            bins bank[] = {[0:3]};
        }
    endgroup

    // -------------------------------------------------------------------------
    // CG_WRITE_READ_SAME_ADDR : Port A writes then Port B reads same addr
    //   and vice versa — verifies cross-port memory visibility
    // -------------------------------------------------------------------------
    covergroup cg_cross_port_access;
        cp_access : coverpoint cross_access_sample {
            bins a_write_b_read = {2'b10};  // A wrote, B reading same addr
            bins b_write_a_read = {2'b01};  // B wrote, A reading same addr
        }
    endgroup

    // =========================================================================
    // SAMPLE VARIABLES (class fields driven before each covergroup.sample())
    // =========================================================================
    bit [1:0] op_sample_a;      // {ena, ~wea} — distinguishes wr/rd/dis
    bit [1:0] op_sample_b;
    bit [4:0] addr_sample_a;
    bit [4:0] addr_sample_b;
    bit [7:0] data_sample_a;
    bit [7:0] data_sample_b;
    bit [2:0] coll_sample;      // {same_addr_and_a_writes, a_reads, a_dis}
    bit [1:0] cross_access_sample;

    // =========================================================================
    // CONSTRUCTOR
    // =========================================================================
    function new(
        mailbox #(transaction) mona2scb,
        mailbox #(transaction) monb2scb,
        virtual inf            vinf
    );
        this.mona2scb = mona2scb;
        this.monb2scb = monb2scb;
        this.vinf     = vinf;

        refm          = new();
        qa_sem        = new(1);
        qb_sem        = new(1);
        cycle_a       = 0;
        cycle_b       = 0;

        write_commit_a = 0; write_commit_b = 0; write_block_b = 0;
        read_pass_a    = 0; read_pass_b    = 0;
        read_fail_a    = 0; read_fail_b    = 0;
        read_skip_a    = 0; read_skip_b    = 0;

        cg_port_a          = new();
        cg_port_b          = new();
        cg_addr_a          = new();
        cg_addr_b          = new();
        cg_data_a          = new();
        cg_data_b          = new();
        cg_cross_op        = new();
        cg_collision       = new();
        cg_bank_a          = new();
        cg_bank_b          = new();
        cg_cross_port_access = new();
    endfunction

    // =========================================================================
    // TICK TASKS
    // =========================================================================
    task tick_a();
        forever begin @(posedge vinf.clka); cycle_a++; end
    endtask

    task tick_b();
        forever begin @(posedge vinf.clkb); cycle_b++; end
    endtask

    // =========================================================================
    // RECEIVE_A
    // Enqueues Port A transaction. Also samples Port A covergroups.
    // =========================================================================
    task receive_a();
        transaction tr;
        scb_entry_t e;
        forever begin
            mona2scb.get(tr);

            e.is_write     = tr.wea;
            e.addr         = tr.addra;
            e.data         = tr.dina;
            e.issued_cycle = cycle_a;
            e.b_blocked    = 0;
            e.snap_ena     = 0;
            e.snap_wea     = 0;

            // ----------------------------------------------------------------
            // Sample Port A covergroups
            // ----------------------------------------------------------------
            op_sample_a   = {tr.ena, ~tr.wea};   // write={1,0} rd={1,1} dis={0,x}
            if (!tr.ena) op_sample_a = 2'b00;
            addr_sample_a = tr.addra;
            data_sample_a = tr.dina;

            cg_port_a.sample();
            cg_addr_a.sample();
            if (tr.ena && tr.wea) cg_data_a.sample();   // data only meaningful on write
            cg_bank_a.sample();

            qa_sem.get(1);
            pending_a.push_back(e);
            qa_sem.put(1);

            $display("[SCB_A ENQUEUE] %s ADDR=%0h DATA=%0h CYC=%0d T=%0t",
                     e.is_write ? "WRITE":"READ",
                     e.addr, e.data, e.issued_cycle, $time);
        end
    endtask

    // =========================================================================
    // RECEIVE_B
    // Enqueues Port B transaction. Evaluates collision at entry time.
    // Samples Port B and cross covergroups.
    // =========================================================================
    task receive_b();
        transaction tr;
        scb_entry_t e;
        forever begin
            monb2scb.get(tr);

            e.is_write     = tr.web;
            e.addr         = tr.addrb;
            e.data         = tr.dinb;
            e.issued_cycle = cycle_b;

            // Snapshot of Port A at this posedge clkb (driven negedge clka,
            // stable at posedge clkb) — used for cg_cross_op
            e.snap_ena = vinf.ena;
            e.snap_wea = vinf.wea;

            // ----------------------------------------------------------------
            // Collision detection: mirrors ram.sv wr_web[0] logic
            //   blocked when same addr AND Port A is actively writing
            // ----------------------------------------------------------------
            if (e.is_write && vinf.ena && vinf.wea && (vinf.addra == tr.addrb))
                e.b_blocked = 1;
            else
                e.b_blocked = 0;

            // ----------------------------------------------------------------
            // Sample Port B covergroups
            // ----------------------------------------------------------------
            op_sample_b   = {tr.enb, ~tr.web};
            if (!tr.enb) op_sample_b = 2'b00;
            addr_sample_b = tr.addrb;
            data_sample_b = tr.dinb;

            // For cross_op: use the snapshot of Port A taken at this posedge
            if (!e.snap_ena)         op_sample_a = 2'b00;       // A disabled
            else if (e.snap_wea)     op_sample_a = 2'b10;       // A writing
            else                     op_sample_a = 2'b11;       // A reading

            cg_port_b.sample();
            cg_addr_b.sample();
            if (tr.enb && tr.web) cg_data_b.sample();
            cg_bank_b.sample();
            cg_cross_op.sample();   // cross uses op_sample_a + op_sample_b

            // Collision covergroup
            if (tr.enb && tr.web && (vinf.addra == tr.addrb)) begin
                if (vinf.ena && vinf.wea)         coll_sample = 3'b100; // blocked
                else if (vinf.ena && !vinf.wea)   coll_sample = 3'b010; // A reading
                else if (!vinf.ena)               coll_sample = 3'b001; // A disabled
                else                              coll_sample = 3'b000;
            end else
                coll_sample = 3'b000;
            cg_collision.sample();

            qb_sem.get(1);
            pending_b.push_back(e);
            qb_sem.put(1);

            $display("[SCB_B ENQUEUE] %s ADDR=%0h DATA=%0h CYC=%0d BLOCKED=%0b T=%0t",
                     e.is_write ? "WRITE":"READ",
                     e.addr, e.data, e.issued_cycle, e.b_blocked, $time);
        end
    endtask

    // =========================================================================
    // CHECK_LOOP_A
    // Every posedge clka, #2 after (tick updated, monitor delivered):
    //   age = cycle_a - issued_cycle
    //   WRITE age==WRITE_LATENCY → commit to refm
    //   READ  age==READ_LATENCY  → sample douta, compare
    // =========================================================================
    task check_loop_a();
        forever begin
            @(posedge vinf.clka);
            #2;

            qa_sem.get(1);
            begin : scan_a
                int idx = 0;
                while (idx < pending_a.size()) begin
                    scb_entry_t e   = pending_a[idx];
                    longint     age = cycle_a - e.issued_cycle;

                    if (e.is_write && (age == vinf.WRITE_LATENCY)) begin
                        refm.predict_write(e.addr, e.data);
                        write_commit_a++;
                        $display("[SCB_A WRITE_COMMIT] ADDR=%0h DATA=%0h CYC_ISS=%0d CYC_NOW=%0d T=%0t",
                                  e.addr, e.data, e.issued_cycle, cycle_a, $time);
                        pending_a.delete(idx);

                    end else if (!e.is_write && (age == vinf.READ_LATENCY)) begin
                        scb_entry_t re = e;
                        pending_a.delete(idx);
                        qa_sem.put(1);

                        fork automatic scb_entry_t fe = re;
                        begin
                            bit [7:0] exp, act;
                            bit       v;
                            act = vinf.douta;
                            refm.predict_read(fe.addr, exp, v);

                            // Cross-port access coverage:
                            // Was this address recently written by Port B?
                            begin
                                bit bwrote;
                                refm.sem.get(1);
                                bwrote = refm.valid[fe.addr];
                                refm.sem.put(1);
                                if (bwrote) begin
                                    cross_access_sample = 2'b01;  // B wrote, A reading
                                    cg_cross_port_access.sample();
                                end
                            end

                            if (!v) begin
                                read_skip_a++;
                                $display("[PORT_A SKIP] ADDR=%0h NEVER_WRITTEN CYC_ISS=%0d T=%0t",
                                          fe.addr, fe.issued_cycle, $time);
                            end else if (exp === act) begin
                                read_pass_a++;
                                $display("[PORT_A PASS] ADDR=%0h EXP=%0h ACT=%0h CYC_ISS=%0d T=%0t",
                                          fe.addr, exp, act, fe.issued_cycle, $time);
                            end else begin
                                read_fail_a++;
                                $display("[PORT_A FAIL] ADDR=%0h EXP=%0h ACT=%0h CYC_ISS=%0d T=%0t",
                                          fe.addr, exp, act, fe.issued_cycle, $time);
                            end
                        end
                        join_none

                        qa_sem.get(1);
                    end else
                        idx++;
                end
            end : scan_a
            qa_sem.put(1);
        end
    endtask

    // =========================================================================
    // CHECK_LOOP_B
    // =========================================================================
    task check_loop_b();
        forever begin
            @(posedge vinf.clkb);
            #2;

            qb_sem.get(1);
            begin : scan_b
                int idx = 0;
                while (idx < pending_b.size()) begin
                    scb_entry_t e   = pending_b[idx];
                    longint     age = cycle_b - e.issued_cycle;

                    if (e.is_write && (age == vinf.WRITE_LATENCY)) begin
                        if (e.b_blocked) begin
                            write_block_b++;
                            $display("[SCB_B WRITE_BLOCKED] ADDR=%0h DATA=%0h (Port A wins) T=%0t",
                                      e.addr, e.data, $time);
                        end else begin
                            refm.predict_write(e.addr, e.data);
                            write_commit_b++;
                            $display("[SCB_B WRITE_COMMIT] ADDR=%0h DATA=%0h CYC_ISS=%0d CYC_NOW=%0d T=%0t",
                                      e.addr, e.data, e.issued_cycle, cycle_b, $time);
                        end
                        pending_b.delete(idx);

                    end else if (!e.is_write && (age == vinf.READ_LATENCY)) begin
                        scb_entry_t re = e;
                        pending_b.delete(idx);
                        qb_sem.put(1);

                        fork automatic scb_entry_t fe = re;
                        begin
                            bit [7:0] exp, act;
                            bit       v;
                            act = vinf.doutb;
                            refm.predict_read(fe.addr, exp, v);

                            // Cross-port access coverage:
                            // Was this address written by Port A?
                            begin
                                bit awrote;
                                refm.sem.get(1);
                                awrote = refm.valid[fe.addr];
                                refm.sem.put(1);
                                if (awrote) begin
                                    cross_access_sample = 2'b10;  // A wrote, B reading
                                    cg_cross_port_access.sample();
                                end
                            end

                            if (!v) begin
                                read_skip_b++;
                                $display("[PORT_B SKIP] ADDR=%0h NEVER_WRITTEN CYC_ISS=%0d T=%0t",
                                          fe.addr, fe.issued_cycle, $time);
                            end else if (exp === act) begin
                                read_pass_b++;
                                $display("[PORT_B PASS] ADDR=%0h EXP=%0h ACT=%0h CYC_ISS=%0d T=%0t",
                                          fe.addr, exp, act, fe.issued_cycle, $time);
                            end else begin
                                read_fail_b++;
                                $display("[PORT_B FAIL] ADDR=%0h EXP=%0h ACT=%0h CYC_ISS=%0d T=%0t",
                                          fe.addr, exp, act, fe.issued_cycle, $time);
                            end
                        end
                        join_none

                        qb_sem.get(1);
                    end else
                        idx++;
                end
            end : scan_b
            qb_sem.put(1);
        end
    endtask

    // =========================================================================
    // RUN
    // =========================================================================
    task run();
        fork
            tick_a();
            tick_b();
            receive_a();
            receive_b();
            check_loop_a();
            check_loop_b();
        join_none
    endtask

    // =========================================================================
    // REPORT — detailed breakdown explains every counter
    // =========================================================================
    function void report();
        int total_checks, total_pass, total_fail;
        total_pass   = read_pass_a   + read_pass_b;
        total_fail   = read_fail_a   + read_fail_b;
        total_checks = total_pass + total_fail
                     + read_skip_a + read_skip_b;

        $display("\n====================================================");
        $display("  SCOREBOARD DETAILED REPORT");
        $display("----------------------------------------------------");
        $display("  WRITE OPERATIONS");
        $display("    Port A writes committed  : %0d", write_commit_a);
        $display("    Port B writes committed  : %0d", write_commit_b);
        $display("    Port B writes blocked    : %0d  (collision: Port A wins)",
                  write_block_b);
        $display("----------------------------------------------------");
        $display("  READ CHECKS");
        $display("    Port A  PASS             : %0d", read_pass_a);
        $display("    Port A  FAIL             : %0d", read_fail_a);
        $display("    Port A  SKIP (unwritten) : %0d", read_skip_a);
        $display("    Port B  PASS             : %0d", read_pass_b);
        $display("    Port B  FAIL             : %0d", read_fail_b);
        $display("    Port B  SKIP (unwritten) : %0d", read_skip_b);
        $display("----------------------------------------------------");
        $display("  TOTALS");
        $display("    Total read checks        : %0d", total_checks);
        $display("    Total PASS               : %0d", total_pass);
        $display("    Total FAIL               : %0d", total_fail);
        $display("----------------------------------------------------");
        $display("  NOTE: PASS count > READ_COUNT is expected.");
        $display("  W5B in the write phase sends wea=0 (read) for Port A");
        $display("  while Port B writes, so those 8 Port A reads are also");
        $display("  checked by the scoreboard.");
        $display("====================================================");
        $display("  RESULT: %s",
            (total_fail == 0) ? "*** ALL TESTS PASSED ***"
                              : "*** TESTS FAILED ***");
        $display("====================================================\n");

        // ----------------------------------------------------------------
        // FUNCTIONAL COVERAGE SUMMARY
        // ----------------------------------------------------------------
        $display("====================================================");
        $display("  FUNCTIONAL COVERAGE SUMMARY");
        $display("----------------------------------------------------");
        $display("  cg_port_a        : %.1f%%", cg_port_a.get_coverage());
        $display("  cg_port_b        : %.1f%%", cg_port_b.get_coverage());
        $display("  cg_addr_a        : %.1f%%", cg_addr_a.get_coverage());
        $display("  cg_addr_b        : %.1f%%", cg_addr_b.get_coverage());
        $display("  cg_data_a        : %.1f%%", cg_data_a.get_coverage());
        $display("  cg_data_b        : %.1f%%", cg_data_b.get_coverage());
        $display("  cg_cross_op      : %.1f%%", cg_cross_op.get_coverage());
        $display("  cg_collision     : %.1f%%", cg_collision.get_coverage());
        $display("  cg_bank_a        : %.1f%%", cg_bank_a.get_coverage());
        $display("  cg_bank_b        : %.1f%%", cg_bank_b.get_coverage());
        $display("  cg_cross_port    : %.1f%%", cg_cross_port_access.get_coverage());
        $display("====================================================\n");
    endfunction

endclass
