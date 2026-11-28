PLATFORM := gateway-api istio
apply-platform:
	kubectl apply -k platform/gateway-api/overlays/local
	kustomize build --enable-helm platform/istio/overlays/local | kubectl apply -f -
