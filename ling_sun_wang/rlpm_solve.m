function out = rlpm_solve(model,cfg)
% Ling, Sun, Wang (2018 manuscript), eqs. (2.10)-(2.13), (4.14).
% mu(:,t), A(:,:,t): cumulative risky gross-return model at end of period t.
% R1: known initial risky gross returns; R0: cash gross levels at t=0:T.
% p,q,l,u: m-by-T arrays (forward/backward deviations and support).
% All inputs explicit; cfg.objective = 'printed' or 'algebraic'.
mu=model.mu; A=model.A; R1=model.R1(:); R0=model.R0(:);
p=model.p; q=model.q; l=model.l; u=model.u;
[n,T]=size(mu); m=size(A,2);
assert(T>=2 && isequal(size(A),[n,m,T]));
assert(numel(R1)==n && numel(R0)==T+1 && all(R1>0) && all(R0>0));
assert(isequal(size(p),[m,T],size(q),size(l),size(u)));
assert(all(isfinite([mu(:);A(:);R1;R0;p(:);q(:);l(:);u(:)])));
assert(all(p(:)>0) && all(q(:)>0) && all(l(:)>=0) && all(u(:)>=0));
lambda=cfg.lambda; a=cfg.a; theta=cfg.theta; epsilon=cfg.epsilon;
assert(isscalar(lambda)&&isfinite(lambda)&&lambda>=1);
assert(isscalar(a)&&isfinite(a)&&a>=0);
assert(isscalar(theta)&&theta>=0&&theta<1);
assert(isscalar(epsilon)&&epsilon>0&&epsilon<1);
gamma=epsilon/(T-1); Omega=sqrt(-2*log(gamma));
assert(Omega>=1);
switch char(cfg.objective)
    case 'printed', c=1+gamma;
    case 'algebraic', c=1+lambda;
    otherwise, error('Choose printed or algebraic objective explicitly.');
end
assert(exist('cvx_begin','file')~=0,'Install and configure CVX first.');
cvx_begin quiet
    variables w(n,T) cash(T) buy(n,T-1) sell(n,T-1)
    variables s(m,T-1) v(m,T-1) zeta(m,T-1)
    variables d(m) tau tauh
    expressions h0 h(m) net(n,T-1) ht(m,T-1)
    h0=R0(end)*cash(T)+mu(:,T)'*w(:,T);
    h=A(:,:,T)'*w(:,T);
    minimize(-c*h0+lambda*tau+(lambda*gamma/Omega)*tauh)
    subject to
        w>=0; cash>=0; buy>=0; sell>=0;
        s>=0; v>=0;
        R0(1)*cash(1)+R1'*w(:,1)==1;
        for t=1:T-1
            w(:,t+1)==w(:,t)+buy(:,t)-sell(:,t);
            net(:,t)=((1-theta)*sell(:,t)-(1+theta)*buy(:,t))/R0(t+1);
            ht(:,t)=A(:,:,t)'*net(:,t);
            cash(t)-cash(t+1)+mu(:,t)'*net(:,t)>=Omega*norm(zeta(:,t),2)+s(:,t)'*u(:,t)+v(:,t)'*l(:,t);
            zeta(:,t)>=-p(:,t).*(ht(:,t)+s(:,t)-v(:,t));
            zeta(:,t)>= q(:,t).*(ht(:,t)+s(:,t)-v(:,t));
        end
        d>=p(:,T).*h;
        d>=-q(:,T).*h;
        norm(d,2)<=tauh;
        h0-a+((Omega^2-1)/Omega)*norm(d,2)<=tau;
        tau>=0; tauh>=0;
cvx_end
if ~strcmp(cvx_status,'Solved')
    error('CVX did not report Solved: %s',cvx_status);
end
% Recompute all constraints numerically (CVX expressions may be stale).
h0=R0(end)*cash(T)+mu(:,T)'*w(:,T);
h=A(:,:,T)'*w(:,T);
dmin=max(p(:,T).*h,-q(:,T).*h);
slack=zeros(1,T-1);
dualViolation=0;
for t=1:T-1
    net=((1-theta)*sell(:,t)-(1+theta)*buy(:,t))/R0(t+1);
    ht=A(:,:,t)'*net+s(:,t)-v(:,t);
    slack(t)=cash(t)-cash(t+1)+mu(:,t)'*net-Omega*norm(zeta(:,t))-s(:,t)'*u(:,t)-v(:,t)'*l(:,t);
    dualViolation=max([dualViolation;-p(:,t).*ht-zeta(:,t);q(:,t).*ht-zeta(:,t)]);
end
balance=w(:,2:end)-w(:,1:end-1)-buy+sell;
viol=max([0;abs(R0(1)*cash(1)+R1'*w(:,1)-1);abs(balance(:));-slack(:);dualViolation;-w(:);-cash(:);-buy(:);-sell(:);-s(:);-v(:);dmin-d;norm(d)-tauh;h0-a+((Omega^2-1)/Omega)*norm(d)-tau;-tau;-tauh]);
if viol>1e-6
    error('Constraint residual %.3g exceeds 1e-6.',viol);
end
out=struct('w',w,'cash',cash,'buy',buy,'sell',sell,'h0',h0,'h',h,'d',d,'dmin',dmin,'tau',tau,'tauh',tauh,'objective',-c*h0+lambda*tau+lambda*gamma/Omega*tauh,'status',cvx_status,'Omega',Omega,'gamma',gamma,'robustSlack',slack,'maxViolation',viol,'initialDollarWeights',[R0(1)*cash(1);R1.*w(:,1)],'objectiveMode',cfg.objective);
end
