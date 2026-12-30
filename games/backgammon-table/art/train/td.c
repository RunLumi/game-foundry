// Self-play trainer for Backgammon Table's position judge. V(me,opp)=P(me wins | opp to roll).
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdint.h>
#define NI 199
#define NH 48
typedef struct{int8_t s[2][26];}Pos; // s[side][0]=off,1..24,25=bar, own pips
typedef struct{float w[NI][NH],b[NH],v[NH],c;}Net;
static uint64_t rs;static uint32_t rnd(){rs^=rs<<13;rs^=rs>>7;rs^=rs<<17;return rs>>32;}
static float uf(){return rnd()/4294967296.f;}static int die(){return 1+rnd()%6;}
static int feats(const int8_t*me,const int8_t*op,int*ix,float*x){int n=0,pm=0,po=0,tm=0,to=0;
 for(int s=0;s<2;s++){const int8_t*r=s?op:me;int o=s*98;
  for(int p=1;p<=24;p++){int c=r[p];if(!c)continue;int i=o+(p-1)*4;
   if(s){po+=p*c;to=p;}else{pm+=p*c;tm=p;}
   ix[n]=i;x[n++]=1;if(c>=2){ix[n]=i+1;x[n++]=1;}if(c>=3){ix[n]=i+2;x[n++]=1;}if(c>=4){ix[n]=i+3;x[n++]=(c-3)*.5f;}}
  if(r[25]){ix[n]=o+96;x[n++]=r[25]*.5f;if(s){po+=25*r[25];to=25;}else{pm+=25*r[25];tm=25;}}
  if(r[0]){ix[n]=o+97;x[n++]=r[0]/15.f;}}
 ix[n]=196;x[n++]=pm/167.f;ix[n]=197;x[n++]=po/167.f;
 if(tm+to>25){ix[n]=198;x[n++]=1;}
 return n;}
static float eval(const Net*N,const int8_t*me,const int8_t*op,float*h,int*ix,float*x,int*pn){
 if(me[0]==15)return 1;if(op[0]==15)return 0;
 int n=feats(me,op,ix,x);float a[NH];memcpy(a,N->b,sizeof a);
 for(int k=0;k<n;k++){const float*w=N->w[ix[k]];float f=x[k];for(int j=0;j<NH;j++)a[j]+=w[j]*f;}
 float z=N->c;for(int j=0;j<NH;j++){h[j]=1.f/(1.f+expf(-a[j]));z+=h[j]*N->v[j];}
 *pn=n;return 1.f/(1.f+expf(-z));}
static float ev(const Net*N,const Pos*p,int s){float h[NH],x[80];int ix[80],n;return eval(N,p->s[s],p->s[1-s],h,ix,x,&n);}
static void train(Net*N,const Pos*p,int s,float target,float al){
 float h[NH],x[80];int ix[80],n;if(p->s[s][0]==15||p->s[1-s][0]==15)return;
 float y=eval(N,p->s[s],p->s[1-s],h,ix,x,&n);float e=(target-y)*al; // cross-entropy gradient
 float g[NH];for(int j=0;j<NH;j++){g[j]=e*N->v[j]*h[j]*(1-h[j]);N->v[j]+=e*h[j];N->b[j]+=g[j];}N->c+=e;
 for(int k=0;k<n;k++){float*w=N->w[ix[k]];float f=x[k];for(int j=0;j<NH;j++)w[j]+=g[j]*f;}}
// move generation
static Pos out[4000];static int nd[4000],no,maxd,bigd;
static int step(const Pos*p,int s,int f,int d,Pos*q){const int8_t*m=p->s[s],*o=p->s[1-s];if(m[f]<=0)return 0;if(m[25]&&f!=25)return 0;
 int t=f-d;if(t>=1){if(o[25-t]>=2)return 0;*q=*p;q->s[s][f]--;q->s[s][t]++;if(o[25-t]==1){q->s[1-s][25-t]=0;q->s[1-s][25]++;}return 1;}
 for(int i=7;i<=25;i++)if(m[i])return 0;if(t<0)for(int i=f+1;i<=6;i++)if(m[i])return 0;*q=*p;q->s[s][f]--;q->s[s][0]++;return 1;}
static void add(const Pos*p,int depth,int fd){if(depth<maxd)return;if(depth>maxd){maxd=depth;no=0;bigd=fd;}
 if(depth==1&&maxd==1){if(fd<bigd)return;if(fd>bigd){bigd=fd;no=0;}}
 for(int i=0;i<no;i++)if(!memcmp(&out[i],p,sizeof*p))return;if(no<4000)out[no++]=*p;}
static void rec(const Pos*p,int s,const int*d,int n,int depth,int top,int fd){
 int any=0;if(depth<n)for(int f=top;f>=1;f--){Pos q;if(step(p,s,f,d[depth],&q)){any=1;rec(&q,s,d,n,depth+1,(d[0]==d[1])?f:25,fd?fd:d[depth]);if(q.s[s][0]==15)add(&q,99,0);}}
 if(!any)add(p,depth,fd);}
static int gen(const Pos*p,int s,int a,int b){no=0;maxd=-1;bigd=0;if(a==b){int d[4]={a,a,a,a};rec(p,s,d,4,0,25,0);}
 else{int d[2]={a,b},e[2]={b,a};rec(p,s,d,2,0,25,0);rec(p,s,e,2,0,25,0);}return no;}
static void init(Pos*p){memset(p,0,sizeof*p);for(int s=0;s<2;s++){p->s[s][24]=2;p->s[s][13]=5;p->s[s][8]=3;p->s[s][6]=5;}}
static int best(const Net*N,const Pos*p,int s,int a,int b,Pos*q,float*bv){int n=gen(p,s,a,b);float m=-1;int bi=0;for(int i=0;i<n;i++){float v=ev(N,&out[i],s);if(v>m){m=v;bi=i;}}*q=out[bi];*bv=m;return n;}
static float match(const Net*A,const Net*B,int g){int w=0;for(int i=0;i<g;i++){Pos p;init(&p);int a,b;do{a=die();b=die();}while(a==b);int s=i&1;
  for(;;){Pos q;float v;best(s?B:A,&p,s,a,b,&q,&v);p=q;if(p.s[s][0]==15){w+=!s;break;}s=1-s;a=die();b=die();}}return (float)w/g;}
int main(int c,char**v){long G=atol(v[1]);rs=atol(v[2])*88172645463325252ull+1;Net*N=calloc(1,sizeof*N),*old=malloc(sizeof*N);
 for(int i=0;i<NI;i++)for(int j=0;j<NH;j++)N->w[i][j]=(uf()-.5f)*.2f;for(int j=0;j<NH;j++)N->v[j]=(uf()-.5f)*.2f;
 if(c>4){FILE*f=fopen(v[4],"rb");if(fread(N,sizeof*N,1,f)!=1)return 2;fclose(f);}
 *old=*N;static Pos H[2000];
 for(long g=1;g<=G;g++){float fr=(float)g/G,al=c>5?atof(v[5])*powf(.1f,fr):(fr<.3f?.1f:.1f*powf(.02f,(fr-.3f)/.7f));
  Pos p;init(&p);int a,b;do{a=die();b=die();}while(a==b);int s=0,n=0;
  for(;n<1999;){Pos q;float bv;best(N,&p,s,a,b,&q,&bv);
   H[n++]=q;p=q;if(p.s[s][0]==15)break;s=1-s;a=die();b=die();}
  // backward TD(lambda=.7) targets: value of afterstate k (side k&1) = 1 - value of afterstate k+1
  float t=1;for(int k=n-2;k>=0;k--){t=1-t;/* target for side k&1 */float y=ev(N,&H[k],k&1);train(N,&H[k],k&1,t,al);t=.7f*t+.3f*y;}
  if(g%(G/20)==0){printf("%ld al %.4f vs prev %.3f\n",g,al,match(N,old,2000));fflush(stdout);*old=*N;FILE*f=fopen(v[3],"wb");fwrite(N,sizeof*N,1,f);fclose(f);}}
 return 0;}
