declare module 'virtual:expo-overview' {
  import type {ComponentType} from 'react';
  const Overview: ComponentType<{navigate: (path: string) => void}>;
  export default Overview;
}
