`timescale 1ns/1ns
module test;
    reg clk=0, rst=1, mode=1, nxt=1, prev=1;
    wire pin;
    wire [5:0] sel;
    wire [7:0] dig;
    always #10 clk=~clk;
    shapes #(.FILTER(8),.PERIOD(400000)) dut(clk,rst,mode,nxt,prev,pin,sel,dig);
    task verify(input integer id, input bit auto_on);
        reg [63:0] mask;
        reg [23:0] color, word;
        reg [6:0] segments;
        integer p,b;
        time edge_at, last;
        begin
            case(id)
                1: begin mask=64'h1818ff7e3c3c66c3; color=24'h0c1800; segments='h79; end
                2: begin mask=64'h66ffffff7e3c1800; color=24'h001802; segments='h24; end
                3: begin mask=64'h007e424242427e00; color=24'h100018; segments='h30; end
            endcase
            if(dut.requested!==id-1) $fatal(1,"request %d",id);
            @(posedge dut.sending);
            for(p=0;p<64;p=p+1) begin
                word=mask[63-p]?color:0;
                for(b=23;b>=0;b=b-1) begin
                    @(posedge pin);
                    edge_at=$time;
                    if((p||b!=23) && edge_at-last!=1200) $fatal(1,"period");
                    last=edge_at;
                    @(negedge pin);
                    if($time-edge_at!=(word[b]?600:300)) $fatal(1,"pixel %d",p);
                end
            end
            @(posedge pin);
            if($time-last!=301200) $fatal(1,"reset");
            wait(sel==6'b011111);
            if(dig!=={!auto_on,segments}) $fatal(1,"digit %d",id);
            $display("PASS image %d auto=%b",id,auto_on);
        end
    endtask
    initial begin
        #1 rst=0; #40 rst=1;
        verify(1,0);
        nxt=0; #60 nxt=1; #400;
        if(dut.requested!==0) $fatal(1,"bounce");
        nxt=0; #500; verify(2,0); // 保持按下，不能连跳
        nxt=1; #500; nxt=0; #500; nxt=1;
        verify(3,0);
        nxt=0; #500; nxt=1;
        verify(1,0);
        prev=0; #500; prev=1;
        verify(3,0);
        mode=0; #500; mode=1;
        prev=0; #500; prev=1;
        verify(3,1);
        repeat(210000) @(negedge clk);
        wait(dut.requested==0);
        verify(1,1);
        wait(dut.requested==1);
        verify(2,1);
        mode=0; #500; mode=1;
        repeat(410000) @(negedge clk);
        verify(2,0);
        rst=0; #40;
        if(pin!==0 || sel!==63) $fatal(1,"reset");
        rst=1; verify(1,0);
        $display("PASS all");
        $finish;
    end
    initial #100000000 $fatal(1,"timeout");
endmodule
