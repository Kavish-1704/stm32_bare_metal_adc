/*Firstly lets talk about the adc type used in out mcu and how does it work
The type of adc used in STM32 is called the SAR type i.e successive approximation adc that is a low power application adc
the key parameters that tell us about the adc are 
*sampling rate number of comparisions performed per second
*resolution the number of output bits of the adc 
*power dissipation decides the poser efficiency of the converter
So basically it works on the principle of binary search and approximation 
the basic work flow of the adc is as follows
first we give an analog input signal to the adc and that voltage is then sent to a capacitor that stores or captures that specific voltage so that there is no sudden change afterwards in out calculations 
after a specific amount of time the switch that connects the input analog signal resistor is disconnected and then the voltage in the capacitor is sent to a comparator that compares the voltage to the SAR logic controls approximation 
if the approximation is higher then the bit would be choosen as 0 i.e we are throwing away the guess and when it is lower we assign it as 1 i.e we are keeping the value
*The amount of time the capture switch remains closed for the capacitor the capture the voltage is called the sampling time==
*/
.syntax unified
.thumb
.cpu cortex-m4

//Fistly writing the registers addresses
.equ RCC_BASE, 0x40023800
.equ RCC_APB2ENR, 0x44

.equ ADC1_BASE, 0x40012000
.equ ADC_SMPR1, 0x0C
.equ ADC_SQR3, 0x34
.equ ADC_CR2, 0x08
.equ ADC_SR, 0x00
.equ ADC_DR, 0x4C
.equ ADC_CCR, 0x304
.global adc_init
.global adc_read
.global adc_convert
.global adc_main

adc_main:
    BL adc_init             // 1. Setup the ADC (Run once)

loop:
    BL adc_read             // 2. Take a measurement -> Result in R0
    BL adc_convert          // 3. Convert R0 to Celsius -> Result in R0
    
    LDR R1, =temp_var
    STR R0, [R1]

    
    B loop                  // 4. Do it forever
adc_init:
// ENABLING THE CLOCK
	LDR R0, =RCC_BASE
	LDR R1, [R0,#RCC_APB2ENR]
	ORR R1, R1, #0x100
	STR R1, [R0,#RCC_APB2ENR]

// SETTING THE SAMPLING TIME FOR THE CHANNEL 18 

LDR R0, =ADC1_BASE
LDR R1, [R0,#ADC_SMPR1]
ORR R1, R1, #(7<<24)
STR R1, [R0,#ADC_SMPR1]


//SETTING THE SEQUENCE 
LDR R0 , = ADC1_BASE
LDR R1, [R0,#ADC_SQR3]
ORR R1, R1, #(18<<0)
STR R1, [R0,#ADC_SQR3]

/* We must use ADC_CCR (Offset 0x304), NOT ADC_CR2 */
    LDR R1, [R0, #ADC_CCR]      /* Load the Common Control Register */
    ORR R1, R1, #(1 << 23)      /* Set Bit 23 (TSVREFE) */
    STR R1, [R0, #ADC_CCR]

// WAKING UP TH3 SENSOR
LDR R0, =ADC1_BASE
LDR R1, [R0,#ADC_CR2]
ORR R1, R1, #(1<<0)

STR R1, [R0, #ADC_CR2]

BX LR





adc_read:

// STARTING THE CONVERSATION 
LDR R0, =ADC1_BASE
LDR R1, [R0,#ADC_CR2]
ORR R1, R1, #(1<<30)
STR R1, [R0,#ADC_CR2]

// POLLING (I.E WAITING FOR THE RESULT OF THE CONVERSATION)

wait_loop:
LDR R1, [R0,#ADC_SR]
TST R1,#(1<<1)
BEQ wait_loop

LDR R0, [R0,#ADC_DR]

BX LR

/*FORMULA EXPLANATION:
   The sensor follows the formula: T = ((Vsense - V25) / Avg_Slope) + 25
   
   We use Fixed Point Math (Integers) to avoid Floating Point complexity:
   1. Convert Voltage to Millivolts:  mV = (ADC_Value * 3300) / 4095
   2. Standard V25 = 0.76V (760mV)
   3. Standard Slope = 2.5 mV/C
   
   Simplified Integer Formula:
   Temp = [ (mV - 760) * 2 ] / 5  + 25*/
adc_convert:

PUSH {R4,LR}

// CONVERTING THE RAW VOLTAGE TO MILIVOLTS
LDR R1, = 3300// AS 3.3 V IS THE HIGH POINT OF OUT MCU
MUL R0, R0 ,R1

LDR R1, = 4095
UDIV R0, R0,R1

SUB R0 , R0 , #760

LSL R0, R0 , #1 // MULTIPLICATION BY 2


MOV R1, #5
SDIV R0 , R0 , R1 // SDIV REQUIRES BOTH THE NUMBERS IN REGISTER

ADD R0, R0, #25
POP {R4,PC}



