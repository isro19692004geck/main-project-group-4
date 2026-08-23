clc 
clear all; close all;
serialportlist("available")

s = serialport("COM5", 115200);

while true
    msg = readline(s);
    disp(msg);
end