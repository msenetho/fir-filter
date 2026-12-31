#include "xparameters.h"
#include "xfir.h"
#include "xil_printf.h"
#include "xil_types.h"
#include "fir_test_vectors.h"

#define SAMPLE_COUNT FIR_TEST_SAMPLE_COUNT
#define POLL_LIMIT   1000000U

int main(void)
{
    XFir fir;
    int status;
    u32 i;
    u32 polls;
    u32 passed = 0U;
    s32 actual;

    xil_printf("\r\nFIR HARDWARE TEST\r\n");
    xil_printf("FIR base: %08x\r\n",
               (unsigned int)XPAR_FIR_0_BASEADDR);

    /* SDT initialization uses the peripheral's base address. */
    status = XFir_Initialize(
        &fir, (UINTPTR)XPAR_FIR_0_BASEADDR);

    if (status != XST_SUCCESS) {
        xil_printf("FAIL: driver initialization, status=%d\r\n",
                   status);
        return 1;
    }

    /* Each start command should process exactly one sample. */
    XFir_DisableAutoRestart(&fir);

    for (i = 0U; i < SAMPLE_COUNT; ++i) {
        XFir_Set_x(&fir, (u32)input[i]);
        XFir_Start(&fir);

        /* Wait for completion, with a bounded polling loop. */
        for (polls = 0U; polls < POLL_LIMIT; ++polls) {
            if (XFir_IsDone(&fir) != 0U) {
                break;
            }
        }

        if (polls == POLL_LIMIT) {
            xil_printf("FAIL: timeout at sample %d\r\n",
                       (int)i);
            return 1;
        }

        /* Interpret the register contents as a signed result. */
        actual = (s32)XFir_Get_y(&fir);

        xil_printf("%d: x=%d expected=%d actual=%d ",
                   (int)i,
                   (int)input[i],
                   (int)expected[i],
                   (int)actual);

        if (actual == expected[i]) {
            ++passed;
            xil_printf("PASS\r\n");
        } else {
            xil_printf("FAIL\r\n");
        }
    }

    xil_printf("SUMMARY: %d/%d passed\r\n",
               (int)passed, (int)SAMPLE_COUNT);

    return (passed == SAMPLE_COUNT) ? 0 : 1;
}