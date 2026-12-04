import { BorderBeam } from 'border-beam';
// Keeps the server's markup inside the beam as it is; islands inside it mount afterwards.
export default (el: HTMLElement, props: any) => {
  const html = el.innerHTML;
  return (
    <BorderBeam theme="auto" {...props}>
      <div style={{ display: 'contents' }} dangerouslySetInnerHTML={{ __html: html }} />
    </BorderBeam>
  );
};
