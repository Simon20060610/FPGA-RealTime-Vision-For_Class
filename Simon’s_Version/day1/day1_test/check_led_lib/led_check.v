module led(
    input               clk,
    input               rst_n,
    output reg [3:0]    led
);

    parameter TIME_1S = 26'd50_000_000;
    reg      [25:0] cnt;

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n)
            cnt <= 26'd0;
        else if(cnt == TIME_1S - 1)
            cnt <= 26'd0;
        else
            cnt <= cnt + 1;
    end

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n)
            led <= 4'b0000;
        else if(cnt == TIME_1S - 1)
            led <= ~led;
        else 
            led <= led;
    end 
endmodule
