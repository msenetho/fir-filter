/*
	Filename: fir.cpp
		FIR lab wirtten for WES/CSE237C class at UCSD.

	INPUT:
		x: signal (chirp)

	OUTPUT:
		y: filtered output

*/

#include "fir.h"

void fir (
  data_t *y,
  data_t x
  )
{
	// HLS interface, bundled to fit AXI4-lite
	#pragma HLS INTERFACE mode=s_axilite port=x bundle=control
	#pragma HLS INTERFACE mode=s_axilite port=y bundle=control
	#pragma HLS INTERFACE mode=s_axilite port=return bundle=control
	// port = x: Gives software register for supplying input sample
	// port = y: GIves software access to output
	// port = return: Places start/completion on AXI4-Lite
	// bundle = control: Groups into same interface
	
	coef_t c[N] = {53, 0, -91, 0, 313, 500, 313, 0, -91, 0,53};
	// Write your code here
	static
		data_t shift_reg[N];
		acc_t acc;
		int i;

	acc = 0;
	Shift_Accum_Loop:
	for (i = N - 1; i >= 0; i--){
		if (i == 0) {
			acc += x * c[0];
			shift_reg[0] = x;
		} else {
			shift_reg[i] = shift_reg[i - 1];
			acc += shift_reg[i] * c[i];
		}
	}
	*y = acc;
}


