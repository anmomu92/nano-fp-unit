module tpg #(
    parameter WIDTH = 32,
    parameter ROM_WIDTH = 79,
    parameter ROM_DEPTH = 48,
    parameter ROM_ADDR_WIDTH = $clog2(ROM_DEPTH)
) (
    // INPUTS
    input logic clk_i,
    input logic rst_i,
    input logic start_i,
    input logic [ROM_WIDTH-1:0] rom_data_i,
    input logic [2:0] set_i,

    // OUTPUTS
    output logic rom_en_o,
    output logic [ROM_ADDR_WIDTH-1:0] rom_addr_o,
    output logic valid_o,
    output logic done_o,

    output logic [WIDTH-1:0] num_a_o,
    output logic [WIDTH-1:0] num_b_o,
    output logic [1:0] format_a_o,
    output logic [1:0] format_b_o,
    output logic op_code_o,
    output logic [2:0] round_mode_o
);

  //----------
  // LOCALPARAMS
  //----------
  localparam INIT_ADDR = '0;

  // states
  localparam IDLE = 3'd0;
  localparam READ_METADATA = 3'd1;
  localparam READ_STIMULI = 3'd2;
  localparam LOAD_STIMULUS = 3'd3;
  localparam DONE = 3'd4;

  //----------
  // INTERNAL SIGNALS
  //----------
  logic [2:0] cur_state, next_state;

  // rom addresses
  logic [ROM_ADDR_WIDTH-1:0] set_addr;
  logic [ROM_ADDR_WIDTH-1:0] rom_addr;

  // stimuli management
  logic [3:0] stim_count;
  logic [3:0] stim_size;

  // stimuli signals
  logic [2:0] id;
  logic [3:0] size;
  logic [WIDTH-1:0] num_a;
  logic [WIDTH-1:0] num_b;
  logic [1:0] format_a;
  logic [1:0] format_b;
  logic op_code;
  logic [2:0] round_mode;

  //----------
  // CONTINUOUS ASSIGNMENT
  //----------

  //----------
  // COMBINATIONAL LOGIC
  //----------
  always_comb begin : READ_SET_ADDR
    set_addr = '0;

    if (cur_state == READ_METADATA) begin
      case (set_i)
        3'd1: set_addr = rom_data_i[5:0];
        3'd2: set_addr = rom_data_i[11:6];
        3'd3: set_addr = rom_data_i[17:12];
        3'd4: set_addr = rom_data_i[23:18];
        3'd5: set_addr = rom_data_i[29:24];
        3'd6: set_addr = rom_data_i[35:30];
        3'd7: set_addr = rom_data_i[41:36];
        default: set_addr = '0;
      endcase
    end
  end

  //----------
  // SEQUENTIAL LOGIC
  //----------
  always_ff @(posedge clk_i) begin : STATE_MEMORY
    if (rst_i) begin
      cur_state <= IDLE;
      rom_addr <= '0;
      stim_size <= '0;
      stim_count <= '0;

      num_a_o <= '0;
      num_b_o <= '0;
      format_a_o <= '0;
      format_b_o <= '0;
      op_code_o <= '0;
      round_mode_o <= '0;

      valid_o <= 0;
    end else begin
      cur_state <= next_state;

      valid_o   <= 0;

      case (cur_state)
        IDLE: begin
          stim_count <= '0;
          stim_size  <= '0;

          if (start_i) rom_addr <= INIT_ADDR;
        end
        READ_METADATA: begin
          if (set_i >= 3'd1 && set_i <= 3'd7) begin
            rom_addr <= set_addr;
          end else begin
            rom_addr <= '0;
          end
        end
        READ_STIMULI: begin
        end
        LOAD_STIMULUS: begin
          // first entry
          if (stim_count == 0) begin
            stim_size <= rom_data_i[75_72];
          end

          // retrieve stimulus
          num_a_o <= rom_data_i[71:40];
          num_b_o <= rom_data_i[39:8];
          format_a_o <= rom_data_i[7:6];
          format_b_o <= rom_data_i[5:4];
          op_code_o <= rom_data_i[3];
          round_mode_o <= rom_data_i[2:0];

          valid_o <= 1;

          // increase counter and address
          stim_count <= stim_count + 1'b1;
          rom_addr <= rom_addr + 1'b1;
        end
        DONE: begin
        end
        default: begin
          rom_addr <= '0;
        end
      endcase
    end
  end

  always_comb begin : NEXT_STATE_LOGIC
    next_state = cur_state;
    case (cur_state)
      IDLE: begin
        if (start_i) next_state = READ_METADATA;
      end
      READ_METADATA: begin
        if (set_i >= 3'd1 && set_i <= 3'd7) next_state = READ_STIMULI;
        else next_state = DONE;
      end
      READ_STIMULI: begin
        next_state = LOAD_STIMULUS;
      end
      LOAD_STIMULUS: begin
        if (stim_count == 0) begin
          if (rom_data_i[75:72] <= 4'd1) next_state = DONE;
          else next_state = LOAD_STIMULUS;
        end else begin
          if (stim_count + 1'b1 >= stim_size) next_state = DONE;
          else next_state = LOAD_STIMULUS;
        end
      end
      DONE: begin
        next_state = IDLE;
      end
      default: begin
        next_state = IDLE;
      end
    endcase
  end

  always_comb begin : OUTPUT_LOGIC
    rom_en_o = 0;
    rom_addr_o = rom_addr;
    done_o = 0;

    case (cur_state)
      IDLE: begin
        rom_en_o = 0;
      end
      READ_METADATA: begin
        rom_en_o   = 1;
        rom_addr_o = INIT_ADDR;
      end
      READ_STIMULI: begin
        rom_en_o = 1;
      end
      LOAD_STIMULUS: begin
        rom_en_o = 0;
      end
      DONE: begin
        done_o = 1;
      end
      default: begin
        rom_en_o = 0;
        done_o   = 0;
      end
    endcase
  end

endmodule
