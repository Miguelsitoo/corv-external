//
//  CorvExternal-Bridging-Header.h
//
//  Único punto por el que Swift ve el código C/ObjC del bypass. Todo lo demás
//  (kexploit, offsets, krw, kutils, sandbox_escape) queda dentro de Kernel/ y
//  no se expone: desde Swift sólo se llama a las funciones corv_kernel_*.
//
#import "CorvKernel.h"
