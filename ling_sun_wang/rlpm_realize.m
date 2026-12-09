function result = rlpm_realize(plan,model,riskyReturns,rfReturns,theta)
% Execute planned scaled trades with actual compounded prices and cash.
% riskyReturns is T-by-n SIMPLE decimal returns, rfReturns is T-by-1.
% No initial transaction cost (eq. 2.3); no borrowing or shorting.
% Actual cash surplus is retained, not discarded by the relaxed inequality.
[n,T]=size(plan.w); rfReturns=rfReturns(:);
assert(isequal(size(riskyReturns),[T,n])&&numel(rfReturns)==T);
assert(all(isfinite(riskyReturns(:)))&&all(riskyReturns(:)>-1));
assert(all(isfinite(rfReturns))&&all(rfReturns>-1));
assert(isscalar(theta)&&theta>=0&&theta<1);
R=model.R1(:); cash=plan.initialDollarWeights(1);
risky=plan.initialDollarWeights(2:end);
wealth=nan(T+1,1); wealth(1)=cash+sum(risky);
weights=nan(T,n+1); turnover=nan(T-1,1); costs=turnover;
plannedCashSlack=nan(T-1,1); status='complete'; failedPeriod=NaN;
for t=1:T
    weights(t,:)=[cash;risky]'/wealth(t);
    cash=cash*(1+rfReturns(t));
    R=R.*(1+riskyReturns(t,:)');
    risky=risky.*(1+riskyReturns(t,:)');
    if t<T
        b=R.*plan.buy(:,t); s=R.*plan.sell(:,t);
        preTradeWealth=cash+sum(risky);
        fee=theta*sum(b+s);
        newCash=cash+(1-theta)*sum(s)-(1+theta)*sum(b);
        newRisky=risky+b-s;
        plannedCashSlack(t)=newCash-model.R0(t+1)*plan.cash(t+1);
        if newCash< -1e-6 || any(newRisky< -1e-6)
            status='infeasible_realized_trade'; failedPeriod=t; break
        end
        cash=newCash; risky=newRisky;
        turnover(t)=sum(b+s)/preTradeWealth; costs(t)=fee;
    end
    wealth(t+1)=cash+sum(risky);
end
result=struct('wealth',wealth,'periodReturns',wealth(2:end)./wealth(1:end-1)-1,'weights',weights,'turnover',turnover,'costs',costs,'plannedCashSlack',plannedCashSlack,'status',status,'failedPeriod',failedPeriod);
end
