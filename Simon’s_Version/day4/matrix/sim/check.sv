`timescale 1ns/1ns
module check;
    `include "length.vh"
    reg clk=0, rst_n=1;
    wire pin;
    always #10 clk=~clk;
    WS2812B #(.STILL(110000),.MOVIE(108000)) dut(clk,rst_n,pin);
    reg [63:0] images[0:FRAMES-1];
    reg [23:0] rgb;
    integer f,p,b,k;
    time start,previous,last_edge;
    initial begin
        $readmemh("frames.hex",images);
        #1 rst_n=0;
        #39 rst_n=1;
        for(f=0; f<=FRAMES; f=f+1) begin
            // 快速检查只跳过帧间的地址，保留完整的发送波形与自然回绕。
            if ($test$plusargs("sample") && FRAMES>2100 &&
                (f==4 || f==20 || f==1025 || f==2049)) begin
                wait(dut.state_c==3'b100);
                @(negedge clk);
                case(f)
                    4: f=18;
                    20: f=1024;
                    1025: f=2048;
                    2049: f=FRAMES-1;
                endcase
                dut.cnt=f-1;
            end
            k=f%FRAMES;
            for(p=0;p<64;p=p+1) begin
                case(k)
                    0: rgb=24'h180c00;
                    1: rgb=24'h180002;
                    2: rgb=24'h001018;
                    default: rgb=24'h090909;
                endcase
                if(!images[k][63-p]) rgb=0;
                rgb={rgb[15:8],rgb[23:16],rgb[7:0]};
                for(b=23;b>=0;b=b-1) begin
                    @(posedge pin);
                    start=$time;
                    if(p==0 && b==23) begin
                        if(f==0 && start<300000) $fatal(1,"startup");
                        if(f>0 && start-previous != (f<=3 ? 2200000 : 2160000))
                            $fatal(1,"gap %0d",f);
                        previous=start;
                    end else if(start-last_edge!=1200) $fatal(1,"period");
                    last_edge=start;
                    @(negedge pin);
                    if($time-start !== (rgb[b] ? 600 : 300))
                        $fatal(1,"frame %0d pixel %0d bit %0d",f,p,b);
                end
            end
        end
        if ($test$plusargs("sample"))
            $display("PASS sampled frames + wrap, GRB, pulses and reset");
        else
            $display("PASS %0d frames + wrap, 1536 bits/frame, GRB, pulses and reset",FRAMES);
        $finish;
    end

    initial begin
        repeat(FRAMES+2) #2300000;
        $fatal(1,"timeout");
    end
endmodule
