import { defineRuntimeConfig } from "@kesplus/kesplus";
// import './icons/icons'
// const initialState = useModel("@@initialState");
export default defineRuntimeConfig({});

export function onAppCreated({ app }) {}

export function defineAccessConfig(config) {
  return {
    ...config,
    ignoreAccess: [...(config.ignoreAccess || []),
'/jiashi/explore','/jiashi/room','/jiashi/stars','/jiashi/diary','/jiashi/stats','/jiashi/manage','/jiashi/apply','/jiashi/mine'],
  };
}
