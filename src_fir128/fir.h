/*
	Filename: fir.h
		Header file
		FIR lab wirtten for WES/CSE237C class at UCSD.

*/

#ifndef FIR_H_
#define FIR_H_

const int N=128;

#include "ap_int.h"

// typedef int coef_t;
// typedef int	data_t;
// typedef int acc_t;

typedef ap_int<5>   coef_t;
typedef int	        data_t;
typedef ap_int<16>	acc_t;

/*
  #include "ap_int.h"
  
  5/18 ran
  typedef ap_int<5>   coef_t;
  typedef int	        data_t;
  typedef ap_int<18>	acc_t;
  
  5/16 ran
  typedef ap_int<5>   coef_t;
  typedef int	        data_t;
  typedef ap_int<16>	acc_t;

  5/15 broke
  typedef ap_int<5>   coef_t;
  typedef int	        data_t;
  typedef ap_int<16>	acc_t;
*/

void fir (
  data_t *y,
  data_t x
  );

#endif
