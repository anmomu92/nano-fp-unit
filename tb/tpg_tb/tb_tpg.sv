`timescale 1ns / 1ps

module tb_tpg;

  // ----------
  // PARAMETERS
  // ----------

  localparam WIDTH          = 32;
  localparam ROM_WIDTH      = 79;
  localparam ROM_DEPTH      = 48;
  localparam ROM_ADDR_WIDTH = 6;

  localparam NUM_SETS       = 7;

  // ----------
  // SIGNALS
  // ----------

  logic clk_i;
  logic rst_i;
  logic start_i;
  logic [2:0] set_i;

  logic [ROM_WIDTH-1:0] rom_data_i;
  logic rom_en_o;
  logic [ROM_ADDR_WIDTH-1:0] rom_addr_o;

  logic valid_o;
  logic done_o;

  logic [WIDTH-1:0] num_a_o;
  logic [WIDTH-1:0] num_b_o;
  logic [1:0] format_a_o;
  logic [1:0] format_b_o;
  logic op_code_o;
  logic [2:0] round_mode_o;

  // ----------
  // REFERENCE ROM
  // ----------

  logic [ROM_WIDTH-1:0] reference_mem[0:ROM_DEPTH-1];

  // ----------
  // EXPECTED SET INFORMATION
  // ----------

  integer set_start[1:7];
  integer set_size[1:7];

  integer errors;
  integer total_checked;

  // ----------
  // DUT
  // ----------

  tpg #(
      .WIDTH(WIDTH),
      .ROM_WIDTH(ROM_WIDTH),
      .ROM_DEPTH(ROM_DEPTH),
      .ROM_ADDR_WIDTH(ROM_ADDR_WIDTH)
  ) dut (
      .clk_i(clk_i),
      .rst_i(rst_i),
      .start_i(start_i),
      .rom_data_i(rom_data_i),
      .set_i(set_i),

      .rom_en_o(rom_en_o),
      .rom_addr_o(rom_addr_o),
      .valid_o(valid_o),
      .done_o(done_o),

      .num_a_o(num_a_o),
      .num_b_o(num_b_o),
      .format_a_o(format_a_o),
      .format_b_o(format_b_o),
      .op_code_o(op_code_o),
      .round_mode_o(round_mode_o)
  );

  // ----------
  // LOGIC
  // ----------

  // clock
  initial clk_i = 0;

  always #5 clk_i = ~clk_i;

  // read rom
  always_ff @(posedge clk_i) begin
    if (rom_en_o) begin
      rom_data_i <= reference_mem[rom_addr_o];
    end else begin
      rom_data_i <= '0;
    end
  end

  // check
  task automatic check_stimulus(input integer addr);

    logic [ROM_WIDTH-1:0] expected;

    begin
      expected = reference_mem[addr];

      if (num_a_o !== expected[71:40] ||
                num_b_o !== expected[39:8]  ||
                format_a_o !== expected[7:6] ||
                format_b_o !== expected[5:4] ||
                op_code_o !== expected[3] ||
                round_mode_o !== expected[2:0]) begin

        $display("ERROR: Mismatch at ROM address %0d", addr);

        $display("  Expected NUM_A     = %h", expected[71:40]);
        $display("  Actual NUM_A       = %h", num_a_o);

        $display("  Expected NUM_B     = %h", expected[39:8]);
        $display("  Actual NUM_B       = %h", num_b_o);

        $display("  Expected FORMAT_A  = %b", expected[7:6]);
        $display("  Actual FORMAT_A    = %b", format_a_o);

        $display("  Expected FORMAT_B  = %b", expected[5:4]);
        $display("  Actual FORMAT_B    = %b", format_b_o);

        $display("  Expected OP_CODE   = %b", expected[3]);
        $display("  Actual OP_CODE     = %b", op_code_o);

        $display("  Expected ROUND_MODE = %b", expected[2:0]);
        $display("  Actual ROUND_MODE   = %b", round_mode_o);

        errors = errors + 1;

      end else begin
        $display("PASS: ROM address %0d correctly retrieved", addr);
      end

      total_checked = total_checked + 1;
    end

  endtask

  // ----------
  // TEST ONE SET
  // ----------

  task automatic test_set(input integer id);

    integer count;
    integer expected_addr;

    begin

      $display("");
      $display("----------------------------------------");
      $display("Testing set %0d", id);
      $display("----------------------------------------");

      count = 0;

      expected_addr = set_start[id];

      // Start the TPG.
      @(negedge clk_i);
      set_i   = id;
      start_i = 1;

      @(negedge clk_i);
      start_i = 0;

      // Wait for stimuli and check them.
      while (!done_o) begin

        @(posedge clk_i);
        #1;

        if (valid_o) begin

          if (count >= set_size[id]) begin
            $display("ERROR: Too many stimuli in set %0d", id);
            errors = errors + 1;
          end else begin
            check_stimulus(expected_addr + count);
          end

          count = count + 1;

        end

      end

      // Check the number of stimuli retrieved.
      if (count != set_size[id]) begin

        $display("ERROR: Set %0d: expected %0d stimuli, received %0d", id, set_size[id], count);

        errors = errors + 1;

      end else begin

        $display("PASS: Set %0d: all %0d stimuli retrieved", id, count);

      end

    end

  endtask

  //----------
  // MAIN TEST SEQUENCE
  //----------

  initial begin

    errors = 0;
    total_checked = 0;

    rst_i = 1;
    start_i = 0;
    set_i = 0;

    // Expected starting addresses.
    set_start[1] = 1;
    set_start[2] = 15;
    set_start[3] = 19;
    set_start[4] = 24;
    set_start[5] = 36;
    set_start[6] = 42;
    set_start[7] = 45;

    // Expected set sizes.
    set_size[1] = 14;
    set_size[2] = 4;
    set_size[3] = 5;
    set_size[4] = 12;
    set_size[5] = 6;
    set_size[6] = 3;
    set_size[7] = 3;

    // Load expected ROM contents.
    $readmemh("tpg_directed_tests.mem", reference_mem);

    // Reset.
    repeat (3) @(negedge clk_i);
    rst_i = 0;

    repeat (2) @(negedge clk_i);

    // Test every set.
    for (integer i = 1; i <= NUM_SETS; i = i + 1) begin
      test_set(i);
    end

    // Final report.
    $display("");
    $display("========================================");
    $display("TPG TEST SUMMARY");
    $display("========================================");

    $display("Total stimuli checked: %0d", total_checked);
    $display("Total errors:          %0d", errors);

    if (errors == 0 && total_checked == 47) begin
      $display("RESULT: ALL TESTS PASSED");
    end else begin
      $display("RESULT: TEST FAILED");
    end

    $display("========================================");

    $finish;

  end

  //----------
  // GLOBAL TIMEOUT
  //----------

  initial begin
    #100000;

    $display("ERROR: Simulation timeout");
    $finish;
  end

endmodule
